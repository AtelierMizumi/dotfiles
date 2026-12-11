import ctypes
import importlib.util
import json
import os
from pathlib import Path
import stat
import struct
import tempfile
import time
import unittest
import wave

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
ENROLL_SCRIPT = ROOT / "scripts" / "clean-voice-enroll.py"
PLUGIN_SO = ROOT / "pipewire" / "clean-voice-pvad" / "libclean_voice_pvad.so"

PROFILE_MAGIC = b"CVPVAD01"
PROFILE_BYTES = 300560
EXPECTED_PORTS = [
    "Audio In",
    "Audio Out",
    "Open Threshold",
    "Close Threshold",
    "Hold (ms)",
    "Floor (dB)",
    "Noise Suppression",
    "Noise Floor",
    "Bypass",
    "Target Prob",
]


class LADSPA_Descriptor(ctypes.Structure):
    _fields_ = [
        ("UniqueID", ctypes.c_ulong),
        ("Label", ctypes.c_char_p),
        ("Properties", ctypes.c_int),
        ("Name", ctypes.c_char_p),
        ("Maker", ctypes.c_char_p),
        ("Copyright", ctypes.c_char_p),
        ("PortCount", ctypes.c_ulong),
        ("PortDescriptors", ctypes.POINTER(ctypes.c_int)),
        ("PortNames", ctypes.POINTER(ctypes.c_char_p)),
        ("PortRangeHints", ctypes.c_void_p),
        ("ImplementationData", ctypes.c_void_p),
        ("instantiate", ctypes.CFUNCTYPE(ctypes.c_void_p, ctypes.c_void_p, ctypes.c_ulong)),
        ("connect_port", ctypes.CFUNCTYPE(None, ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_float))),
        ("activate", ctypes.CFUNCTYPE(None, ctypes.c_void_p)),
        ("run", ctypes.CFUNCTYPE(None, ctypes.c_void_p, ctypes.c_ulong)),
        ("run_adding", ctypes.c_void_p),
        ("set_run_adding_gain", ctypes.c_void_p),
        ("deactivate", ctypes.CFUNCTYPE(None, ctypes.c_void_p)),
        ("cleanup", ctypes.CFUNCTYPE(None, ctypes.c_void_p)),
    ]


def load_enroll_module():
    if not ENROLL_SCRIPT.exists():
        raise AssertionError(f"missing enrollment script: {ENROLL_SCRIPT}")
    spec = importlib.util.spec_from_file_location("clean_voice_enroll", ENROLL_SCRIPT)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def load_ladspa_lib():
    if not PLUGIN_SO.exists():
        raise AssertionError(f"missing compiled LADSPA plugin: {PLUGIN_SO}")
    lib = ctypes.CDLL(str(PLUGIN_SO))
    lib.ladspa_descriptor.argtypes = [ctypes.c_ulong]
    lib.ladspa_descriptor.restype = ctypes.POINTER(LADSPA_Descriptor)
    return lib


def write_pcm16_wav(path: Path, samples: np.ndarray, sample_rate: int, channels: int = 1) -> None:
    pcm = np.clip(np.round(samples * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm.tobytes())


def create_synthetic_model_dir(model_dir: Path, seed: int = 42) -> None:
    rng = np.random.default_rng(seed)
    shapes = [
        (296, 256),
        (64, 256),
        (256,),
        (64, 256),
        (64, 256),
        (256,),
        (64, 64),
        (64,),
        (64, 3),
        (3,),
    ]
    header = {}
    offset = 0
    chunks = []
    for idx, shape in enumerate(shapes):
        arr = (rng.normal(0.0, 0.08, size=shape)).astype("<f4")
        raw = arr.tobytes()
        header[f"weight_{idx:03d}"] = {
            "dtype": "F32",
            "shape": list(shape),
            "data_offsets": [offset, offset + len(raw)],
        }
        chunks.append(raw)
        offset += len(raw)

    hdr_bytes = json.dumps(header).encode("utf-8")
    pad = (8 - (len(hdr_bytes) % 8)) % 8
    hdr_bytes += b" " * pad
    (model_dir / "model.safetensors").write_bytes(
        struct.pack("<Q", len(hdr_bytes)) + hdr_bytes + b"".join(chunks)
    )

    np.savez(
        model_dir / "speaker_subspace.npz",
        feat_mean=rng.normal(0.0, 0.5, size=(360,)).astype(np.float32),
        feat_std=rng.uniform(0.5, 1.5, size=(360,)).astype(np.float32),
        proj_lda=rng.normal(0.0, 0.1, size=(360, 256)).astype(np.float32),
        proj_bias=rng.uniform(0.0, 0.1, size=(256,)).astype(np.float32),
        energy_threshold=np.array(-5.5718, dtype=np.float32),
        mel_mean_v1=np.full((40,), -3.5, dtype=np.float32),
        mel_std_v1=np.full((40,), 2.5, dtype=np.float32),
    )


def make_speech_like_signal(duration_s: float, sample_rate: int) -> np.ndarray:
    t = np.arange(int(round(duration_s * sample_rate)), dtype=np.float64) / sample_rate
    env = 0.5 + 0.5 * np.sin(2.0 * np.pi * 3.0 * t)
    sig = (
        0.18 * np.sin(2.0 * np.pi * 180.0 * t)
        + 0.12 * np.sin(2.0 * np.pi * 540.0 * t)
        + 0.07 * np.sin(2.0 * np.pi * 1450.0 * t)
    )
    return (sig * env).astype(np.float32)


def run_plugin_blocks(
    lib,
    profile_path: str | None,
    audio_in: np.ndarray,
    block_size: int = 1024,
    open_th: float = 0.42,
    close_th: float = 0.24,
    hold_ms: float = 320.0,
    floor_db: float = -26.0,
    noise_supp: float = 1.35,
    noise_floor: float = 0.06,
    bypass: float = 0.0,
) -> tuple[np.ndarray, list[float]]:
    old_env = os.environ.get("CLEAN_VOICE_PVAD_PROFILE")
    if profile_path is None:
        os.environ.pop("CLEAN_VOICE_PVAD_PROFILE", None)
    else:
        os.environ["CLEAN_VOICE_PVAD_PROFILE"] = profile_path

    desc_p = lib.ladspa_descriptor(0)
    assert desc_p, "ladspa_descriptor(0) returned NULL"
    desc = desc_p.contents

    handle = desc.instantiate(desc_p, 48000)
    assert handle, "instantiate returned NULL"

    try:
        in_buf = np.zeros(block_size, dtype=np.float32)
        out_buf = np.zeros(block_size, dtype=np.float32)
        c_open = ctypes.c_float(open_th)
        c_close = ctypes.c_float(close_th)
        c_hold = ctypes.c_float(hold_ms)
        c_floor_db = ctypes.c_float(floor_db)
        c_ns = ctypes.c_float(noise_supp)
        c_nf = ctypes.c_float(noise_floor)
        c_bypass = ctypes.c_float(bypass)
        c_prob = ctypes.c_float(0.0)

        desc.connect_port(handle, 0, in_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)))
        desc.connect_port(handle, 1, out_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)))
        desc.connect_port(handle, 2, ctypes.byref(c_open))
        desc.connect_port(handle, 3, ctypes.byref(c_close))
        desc.connect_port(handle, 4, ctypes.byref(c_hold))
        desc.connect_port(handle, 5, ctypes.byref(c_floor_db))
        desc.connect_port(handle, 6, ctypes.byref(c_ns))
        desc.connect_port(handle, 7, ctypes.byref(c_nf))
        desc.connect_port(handle, 8, ctypes.byref(c_bypass))
        desc.connect_port(handle, 9, ctypes.byref(c_prob))

        if desc.activate:
            desc.activate(handle)

        out_chunks = []
        probs = []
        n = len(audio_in)
        for start in range(0, n, block_size):
            chunk = audio_in[start : start + block_size]
            cnt = len(chunk)
            in_buf[:cnt] = chunk
            desc.run(handle, cnt)
            out_chunks.append(out_buf[:cnt].copy())
            probs.append(float(c_prob.value))

        if desc.deactivate:
            desc.deactivate(handle)
        return np.concatenate(out_chunks), probs
    finally:
        desc.cleanup(handle)
        if old_env is None:
            os.environ.pop("CLEAN_VOICE_PVAD_PROFILE", None)
        else:
            os.environ["CLEAN_VOICE_PVAD_PROFILE"] = old_env


class CleanVoicePvadTests(unittest.TestCase):
    def test_build_profile_produces_valid_cvpvad01_binary(self):
        mod = load_enroll_module()
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            model_dir = td / "model"
            model_dir.mkdir()
            create_synthetic_model_dir(model_dir)

            enroll_wav = td / "enroll.wav"
            bg_wav = td / "bg.wav"
            out_bin = td / "pvad-profile.bin"

            write_pcm16_wav(enroll_wav, make_speech_like_signal(2.0, 16000), 16000, channels=1)
            bg_stereo = np.stack(
                [make_speech_like_signal(1.0, 48000) * 0.05, make_speech_like_signal(1.0, 48000) * 0.05],
                axis=-1,
            ).reshape(-1)
            write_pcm16_wav(bg_wav, bg_stereo, 48000, channels=2)

            mod.build_profile(
                enroll_paths=[enroll_wav],
                bg_path=bg_wav,
                model_dir=model_dir,
                out_path=out_bin,
            )

            self.assertTrue(out_bin.exists())
            data = out_bin.read_bytes()
            self.assertEqual(len(data), PROFILE_BYTES)
            mode = stat.S_IMODE(out_bin.stat().st_mode)
            self.assertEqual(mode, 0o600)

            magic, ver, sr, nfft, mel_bins, hid, flags = struct.unpack_from("<8s6I", data, 0)
            self.assertEqual(magic, PROFILE_MAGIC)
            self.assertEqual((ver, sr, nfft, mel_bins, hid, flags), (1, 48000, 1024, 40, 64, 1))

            floats = np.frombuffer(data, dtype="<f4", offset=32)
            self.assertEqual(floats.size, (PROFILE_BYTES - 32) // 4)
            self.assertTrue(np.all(np.isfinite(floats)))

            # bg_mag_48k is located just before mel_weights_40 (257*40 floats from the end)
            bg_offset = floats.size - (257 * 40) - 513
            bg_mag = floats[bg_offset : bg_offset + 513]
            self.assertGreater(float(np.max(bg_mag)), 0.0)

    def test_build_profile_missing_or_empty_enrollment_raises(self):
        mod = load_enroll_module()
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            model_dir = td / "model"
            model_dir.mkdir()
            create_synthetic_model_dir(model_dir)
            out_bin = td / "pvad-profile.bin"

            with self.assertRaises(FileNotFoundError):
                mod.build_profile([td / "nonexistent.wav"], None, model_dir, out_bin)

            empty_wav = td / "empty.wav"
            write_pcm16_wav(empty_wav, np.zeros(0, dtype=np.float32), 16000, channels=1)
            with self.assertRaises(ValueError):
                mod.build_profile([empty_wav], None, model_dir, out_bin)

    def test_ladspa_descriptor_ports(self):
        lib = load_ladspa_lib()
        desc_p = lib.ladspa_descriptor(0)
        self.assertTrue(bool(desc_p))
        desc = desc_p.contents
        self.assertEqual(desc.Label.decode("utf-8"), "clean_voice_pvad_mono")
        self.assertEqual(desc.PortCount, len(EXPECTED_PORTS))
        names = [desc.PortNames[i].decode("utf-8") for i in range(desc.PortCount)]
        self.assertEqual(names, EXPECTED_PORTS)
        self.assertFalse(bool(lib.ladspa_descriptor(1)))

    def test_failsafe_passthrough_when_profile_missing_or_corrupt(self):
        lib = load_ladspa_lib()
        sig = make_speech_like_signal(0.1, 48000)

        with tempfile.TemporaryDirectory() as tmp:
            missing_path = str(Path(tmp) / "missing.bin")
            out_missing, probs_missing = run_plugin_blocks(lib, missing_path, sig)
            np.testing.assert_allclose(out_missing, sig, atol=1e-6)
            self.assertEqual(probs_missing[-1], 1.0)

            corrupt_path = Path(tmp) / "corrupt.bin"
            corrupt_path.write_bytes(b"NOTAVALIDPROFILE")
            out_corrupt, probs_corrupt = run_plugin_blocks(lib, str(corrupt_path), sig)
            np.testing.assert_allclose(out_corrupt, sig, atol=1e-6)
            self.assertEqual(probs_corrupt[-1], 1.0)

    def test_bypass_port_passes_input_through(self):
        mod = load_enroll_module()
        lib = load_ladspa_lib()
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            model_dir = td / "model"
            model_dir.mkdir()
            create_synthetic_model_dir(model_dir)
            enroll_wav = td / "enroll.wav"
            out_bin = td / "pvad-profile.bin"
            write_pcm16_wav(enroll_wav, make_speech_like_signal(1.5, 16000), 16000)
            mod.build_profile([enroll_wav], None, model_dir, out_bin)

            sig = make_speech_like_signal(0.2, 48000)
            out_bypass, _ = run_plugin_blocks(lib, str(out_bin), sig, bypass=1.0)
            np.testing.assert_allclose(out_bypass, sig, atol=1e-6)

    def test_numerical_stability_zero_impulse_fullscale(self):
        mod = load_enroll_module()
        lib = load_ladspa_lib()
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            model_dir = td / "model"
            model_dir.mkdir()
            create_synthetic_model_dir(model_dir)
            enroll_wav = td / "enroll.wav"
            bg_wav = td / "bg.wav"
            out_bin = td / "pvad-profile.bin"
            write_pcm16_wav(enroll_wav, make_speech_like_signal(1.5, 16000), 16000)
            write_pcm16_wav(bg_wav, make_speech_like_signal(0.5, 48000) * 0.02, 48000)
            mod.build_profile([enroll_wav], bg_wav, model_dir, out_bin)

            zeros = np.zeros(4800, dtype=np.float32)
            impulse = np.zeros(4800, dtype=np.float32)
            impulse[100] = 1.0
            fullscale = np.sin(2.0 * np.pi * 1000.0 * np.arange(4800, dtype=np.float32) / 48000.0)

            for sig in (zeros, impulse, fullscale):
                out, probs = run_plugin_blocks(lib, str(out_bin), sig)
                self.assertTrue(np.all(np.isfinite(out)))
                self.assertTrue(all(np.isfinite(p) for p in probs))

    def test_python_vs_c_parity(self):
        mod = load_enroll_module()
        lib = load_ladspa_lib()
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            model_dir = td / "model"
            model_dir.mkdir()
            create_synthetic_model_dir(model_dir, seed=7)
            enroll_wav = td / "enroll.wav"
            out_bin = td / "pvad-profile.bin"
            write_pcm16_wav(enroll_wav, make_speech_like_signal(2.0, 16000), 16000)
            mod.build_profile([enroll_wav], None, model_dir, out_bin)

            # 2.0s deterministic 48kHz test signal (96000 samples = 200 hops of 480)
            sig48 = make_speech_like_signal(2.0, 48000)
            # Pad with 480 zeros so final hop flushes through C OLA
            sig48_padded = np.concatenate([sig48, np.zeros(480, dtype=np.float32)])
            _, c_probs = run_plugin_blocks(
                lib,
                str(out_bin),
                sig48_padded,
                block_size=480,
                noise_supp=0.0,
            )
            py_raw_probs, py_smooth_probs = mod.run_pvad_48k(sig48, out_bin)
            self.assertGreater(len(py_raw_probs), 100)
            # Compare smoothed probability at end of signal (after OLA 480-sample latency offset)
            self.assertLess(abs(c_probs[-1] - float(py_smooth_probs[-1])), 0.03)

    def test_python_vs_c_parity_per_hop_with_denoiser_and_guard(self):
        """run_pvad_48k must track the plugin hop by hop when the profile carries a background
        reference: the plugin computes features on denoised audio, freezes the noise estimate
        while the gate is open, and scales probability down below -55 dBFS."""
        mod = load_enroll_module()
        lib = load_ladspa_lib()
        rng = np.random.default_rng(3)
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            model_dir = td / "model"
            model_dir.mkdir()
            create_synthetic_model_dir(model_dir, seed=7)
            enroll_wav = td / "enroll.wav"
            bg_wav = td / "bg.wav"
            out_bin = td / "pvad-profile.bin"
            write_pcm16_wav(enroll_wav, make_speech_like_signal(2.0, 16000), 16000)
            write_pcm16_wav(bg_wav, rng.normal(0.0, 0.02, 48000).astype(np.float32), 48000)
            mod.build_profile([enroll_wav], bg_wav, model_dir, out_bin)

            noise = rng.normal(0.0, 0.02, 48000 * 3).astype(np.float32)
            sig48 = noise.copy()
            sig48[:48000] += make_speech_like_signal(1.0, 48000)
            sig48[48000:76800] = rng.normal(0.0, 1e-4, 28800)  # 0.6 s below the -55 dBFS guard
            sig48[96000:] += make_speech_like_signal(1.0, 48000)

            # open=0.95 keeps the gate shut (noise estimate adapts); open=0.05 keeps it open (frozen).
            # The last pair sits inside the probability range so the gate opens, holds and closes.
            _, shut_probs = run_plugin_blocks(lib, str(out_bin), sig48, block_size=480,
                                              open_th=0.95, close_th=0.90, noise_supp=1.25)
            mid_open = float(np.quantile(shut_probs, 0.7))
            mid_close = float(np.quantile(shut_probs, 0.4))
            for open_th, close_th in ((0.95, 0.90), (0.05, 0.02), (0.35, 0.20), (mid_open, mid_close)):
                with self.subTest(open_th=open_th):
                    _, c_probs = run_plugin_blocks(
                        lib, str(out_bin), sig48, block_size=480,
                        open_th=open_th, close_th=close_th, hold_ms=320.0,
                        noise_supp=1.25, noise_floor=0.06,
                    )
                    _, py_smooth = mod.run_pvad_48k(
                        sig48, out_bin, open_th=open_th, close_th=close_th, hold_ms=320.0,
                        noise_supp=1.25, noise_floor=0.06,
                    )
                    c = np.asarray(c_probs, dtype=np.float64)
                    self.assertEqual(len(c), len(py_smooth))
                    diff = np.abs(c - py_smooth.astype(np.float64))
                    self.assertLess(float(diff.max()), 1e-4, f"max per-hop diff {diff.max():.4f} at hop {diff.argmax()}")

    def test_real_profile_background_suppression_speech_gate_and_cpu_budget(self):
        state_dir = Path.home() / ".local" / "state" / "clean-voice-mic"
        enroll_wav = state_dir / "enrollment" / "obs-2026-10-13" / "enrollment-ja.wav"
        bg_wav = state_dir / "background-2026-12-02.KEWuU2Fu" / "background.wav"
        model_dir = state_dir / "models" / "personal-vad-v1-et-wpl"
        if not (enroll_wav.exists() and bg_wav.exists() and (model_dir / "model.safetensors").exists()):
            self.skipTest("host enrollment/background/model files not present")

        mod = load_enroll_module()
        lib = load_ladspa_lib()

        with tempfile.TemporaryDirectory() as tmp:
            out_bin = Path(tmp) / "pvad-profile.bin"
            mod.build_profile([enroll_wav], bg_wav, model_dir, out_bin)

            def gate_open_fraction(probs, open_th=0.42, close_th=0.24, hold_hops=32):
                is_open = False
                hang = 0
                opens = 0
                for p in probs:
                    if p >= open_th:
                        is_open = True
                        hang = hold_hops
                    elif is_open:
                        if p >= close_th:
                            hang = hold_hops
                        elif hang > 0:
                            hang -= 1
                        else:
                            is_open = False
                    if is_open:
                        opens += 1
                return opens / max(len(probs), 1)

            # 1) Background noise alone (48kHz stereo -> mono, HPF 85 Hz matching live chain)
            bg_48k = mod.apply_hpf_85(mod.load_audio(bg_wav, target_sr=48000))
            bg_out, bg_probs = run_plugin_blocks(lib, str(out_bin), bg_48k, block_size=1024)
            # Skip first 960 samples of OLA warmup
            bg_in_rms = float(np.sqrt(np.mean(bg_48k[960:] ** 2)))
            bg_out_rms = float(np.sqrt(np.mean(bg_out[1440:] ** 2)))
            atten_db = 20.0 * np.log10(max(bg_in_rms, 1e-12) / max(bg_out_rms, 1e-12))
            self.assertGreaterEqual(atten_db, 20.0, f"expected >=20 dB attenuation on bg, got {atten_db:.1f} dB")
            gate_open_bg = gate_open_fraction(bg_probs[2:], hold_hops=15)
            self.assertLess(gate_open_bg, 0.05)

            # 2) Enrollment speech upsampled 3x (16kHz -> 48kHz) should open gate & preserve speech
            enr_16k = mod.load_audio(enroll_wav, target_sr=16000)
            enr_48k = np.repeat(enr_16k, 3).astype(np.float32)
            enr_out, enr_probs = run_plugin_blocks(lib, str(out_bin), enr_48k, block_size=1024)
            open_frac = gate_open_fraction(enr_probs[3:], hold_hops=15)
            self.assertGreater(open_frac, 0.60, f"expected >60% open on target speech, got {open_frac*100:.1f}%")
            in_rms = float(np.sqrt(np.mean(enr_48k[960:] ** 2)))
            out_rms = float(np.sqrt(np.mean(enr_out[1440:] ** 2)))
            loss_db = 20.0 * np.log10(max(in_rms, 1e-12) / max(out_rms, 1e-12))
            self.assertLess(loss_db, 6.0, f"expected speech RMS preserved within 6 dB, lost {loss_db:.1f} dB")

            # 3) CPU budget: 10s of 48kHz audio (480,000 samples) in 1024-sample quanta < 250 ms CPU time
            bench_sig = np.resize(enr_48k, 480000).astype(np.float32)
            t0 = time.process_time()
            run_plugin_blocks(lib, str(out_bin), bench_sig, block_size=1024)
            cpu_sec = time.process_time() - t0
            self.assertLess(cpu_sec, 0.25, f"10s audio took {cpu_sec*1000:.1f} ms CPU (>2.5% core)")


if __name__ == "__main__":
    unittest.main()
