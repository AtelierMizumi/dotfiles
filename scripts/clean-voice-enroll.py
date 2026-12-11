#!/usr/bin/env python3
"""Build a CVPVAD01 speaker + background profile for libclean_voice_pvad.so."""

from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import wave

import numpy as np

PROFILE_MAGIC = b"CVPVAD01"
PROFILE_VERSION = 1
SAMPLE_RATE_48K = 48000
NFFT_48K = 1024
HOP_48K = 480
WIN_48K = 960
MEL_BINS = 40
HIDDEN_DIM = 64
NFFT_16K = 512
SPEC_BINS_16K = 257

DEFAULT_MODEL_DIR = (
    Path.home() / ".local" / "state" / "clean-voice-mic" / "models" / "personal-vad-v1-et-wpl"
)
DEFAULT_OUT_PATH = Path.home() / ".local" / "state" / "clean-voice-mic" / "pvad-profile.bin"


def design_fir_48k_to_16k() -> np.ndarray:
    """Return 15-tap Hann-windowed sinc lowpass FIR (fc = 7.2 kHz @ 48 kHz)."""
    n_taps = 15
    mid = n_taps // 2
    fc = 7200.0 / 48000.0
    taps = np.empty(n_taps, dtype=np.float64)
    for k in range(n_taps):
        d = k - mid
        sinc = 2.0 * fc if d == 0 else math.sin(2.0 * math.pi * fc * d) / (math.pi * d)
        hann = 0.5 - 0.5 * math.cos(2.0 * math.pi * k / (n_taps - 1))
        taps[k] = sinc * hann
    taps /= np.sum(taps)
    return taps.astype(np.float32)


def decimate_48k_to_16k(wav_48k: np.ndarray) -> np.ndarray:
    """Causal 3x FIR decimation from 48 kHz to 16 kHz matching pvad_ladspa.c."""
    taps = design_fir_48k_to_16k().astype(np.float64)
    x = np.asarray(wav_48k, dtype=np.float64).reshape(-1)
    n_out = len(x) // 3
    if n_out == 0:
        return np.zeros(0, dtype=np.float32)
    padded = np.concatenate([np.zeros(14, dtype=np.float64), x])
    out = np.empty(n_out, dtype=np.float32)
    for i in range(n_out):
        p = i * 3
        out[i] = np.float32(np.dot(padded[p : p + 15], taps))
    return out


def apply_hpf_85(wav_48k: np.ndarray, sample_rate: int = 48000) -> np.ndarray:
    """Apply 85 Hz Q=0.707 2nd-order Butterworth highpass filter (Direct Form II T)."""
    w0 = 2.0 * math.pi * 85.0 / float(sample_rate)
    cos_w0 = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * 0.707)
    a0 = 1.0 + alpha
    b0 = ((1.0 + cos_w0) * 0.5) / a0
    b1 = (-(1.0 + cos_w0)) / a0
    b2 = b0
    a1 = (-2.0 * cos_w0) / a0
    a2 = (1.0 - alpha) / a0

    x = np.asarray(wav_48k, dtype=np.float64).reshape(-1)
    y = np.empty(len(x), dtype=np.float32)
    z1 = 0.0
    z2 = 0.0
    for i, xi in enumerate(x):
        yi = b0 * xi + z1
        z1 = b1 * xi - a1 * yi + z2
        z2 = b2 * xi - a2 * yi
        y[i] = yi
    return y


def _read_wav_pcm16(path: Path) -> tuple[np.ndarray, int]:
    with wave.open(str(path), "rb") as wf:
        sr = wf.getframerate()
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        nf = wf.getnframes()
        raw = wf.readframes(nf)
    if sw != 2:
        raise ValueError(f"unsupported sample width {sw} in {path}")
    if nf == 0:
        return np.zeros(0, dtype=np.float32), sr
    data = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    if ch > 1:
        data = np.mean(data.reshape(-1, ch), axis=1).astype(np.float32)
    return data, sr


def load_audio(path: Path, target_sr: int) -> np.ndarray:
    """Load mono float32 audio at target_sr using stdlib wave, or ffmpeg fallback."""
    path = Path(path)
    if not path.exists():
        raise FileNotFoundError(f"audio file not found: {path}")

    if path.suffix.lower() == ".wav":
        try:
            wav, sr = _read_wav_pcm16(path)
            if wav.size == 0:
                raise ValueError(f"audio file is empty: {path}")
            if sr == target_sr:
                return wav
            if sr == 48000 and target_sr == 16000:
                return decimate_48k_to_16k(wav)
        except wave.Error:
            pass

    cmd = [
        "ffmpeg",
        "-nostdin",
        "-v",
        "error",
        "-i",
        str(path),
        "-ac",
        "1",
        "-ar",
        str(target_sr),
        "-f",
        "f32le",
        "pipe:1",
    ]
    out = subprocess.check_output(cmd)
    wav = np.frombuffer(out, dtype="<f4").copy()
    if wav.size == 0:
        raise ValueError(f"audio file decoded to 0 samples: {path}")
    return wav


def linear_to_mel_weight_matrix(
    num_mel_bins: int,
    num_spec_bins: int,
    sample_rate: int,
    lower_edge_hz: float,
    upper_edge_hz: float,
) -> np.ndarray:
    """HTK linear-to-Mel filterbank matrix matching tf.signal.linear_to_mel_weight_matrix."""
    freqs = np.linspace(0.0, sample_rate / 2.0, num_spec_bins, dtype=np.float64)
    mel = lambda f: 1127.0 * np.log(1.0 + f / 700.0)
    edges = np.linspace(mel(lower_edge_hz), mel(upper_edge_hz), num_mel_bins + 2, dtype=np.float64)
    spec_mels = mel(freqs)[:, None]
    lower_slope = (spec_mels - edges[:-2][None, :]) / (edges[1:-1][None, :] - edges[:-2][None, :])
    upper_slope = (edges[2:][None, :] - spec_mels) / (edges[2:][None, :] - edges[1:-1][None, :])
    weights = np.maximum(0.0, np.minimum(lower_slope, upper_slope))
    weights[0, :] = 0.0
    return weights.astype(np.float32)


def compute_log_mel_16k(wav_16k: np.ndarray, mel_weights: np.ndarray) -> np.ndarray:
    """Compute 10ms-hop 40/80-bin log-Mel features matching Personal VAD 1.0 frontend."""
    wav = np.asarray(wav_16k, dtype=np.float32).reshape(-1)
    if wav.size < 400:
        return np.zeros((0, mel_weights.shape[1]), dtype=np.float32)
    pre = np.empty_like(wav)
    pre[0] = wav[0]
    pre[1:] = wav[1:] - 0.97 * wav[:-1]
    hann = (0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(400, dtype=np.float64) / 400.0)).astype(
        np.float32
    )
    n_frames = 1 + (len(pre) - 400) // 160
    idx = np.arange(400)[None, :] + (np.arange(n_frames) * 160)[:, None]
    frames = pre[idx] * hann[None, :]
    mag = np.abs(np.fft.rfft(frames, n=NFFT_16K)).astype(np.float32)
    return np.log(mag @ mel_weights + 1e-6).astype(np.float32)


def extract_360d_utterance_stats(
    mel_40: np.ndarray,
    mel_80: np.ndarray,
    mel_mean_v1: np.ndarray,
    energy_threshold: float,
) -> np.ndarray:
    """Compute 360-dim utterance speaker statistics matching personal_vad/inference.py."""
    if mel_40.shape[0] == 0 or mel_80.shape[0] == 0:
        raise ValueError("enrollment audio too short (< 25 ms) for feature extraction")
    n_frames = min(mel_40.shape[0], mel_80.shape[0])
    mel_40 = mel_40[:n_frames]
    mel_80 = mel_80[:n_frames]

    frame_energy = np.mean(mel_40[:, 2:34], axis=-1, keepdims=True)
    z_gate = np.clip((frame_energy - float(energy_threshold)) * 1.5, -15.0, 15.0)
    weights = (1.0 / (1.0 + np.exp(-z_gate))).astype(np.float32) + 0.05

    delta_40 = np.zeros_like(mel_40)
    if n_frames > 1:
        delta_40[1:] = mel_40[1:] - mel_40[:-1]

    ref = np.asarray(mel_mean_v1, dtype=np.float32).reshape(1, 40)
    wsum = max(float(np.sum(weights, dtype=np.float64)), 1e-4)

    mean_40 = (np.sum(weights * mel_40, axis=0, dtype=np.float64) / wsum).astype(np.float32)
    sq_40 = (np.sum(weights * (mel_40**2), axis=0, dtype=np.float64) / wsum).astype(np.float32)
    std_40 = np.sqrt(np.maximum(sq_40 - mean_40**2, 1e-4)).astype(np.float32)

    pos_40 = (
        np.sum(weights * np.maximum(mel_40 - ref, 0.0), axis=0, dtype=np.float64) / wsum
    ).astype(np.float32)
    neg_40 = (
        np.sum(weights * np.maximum(ref - mel_40, 0.0), axis=0, dtype=np.float64) / wsum
    ).astype(np.float32)
    drms_40 = np.sqrt(
        np.maximum(np.sum(weights * (delta_40**2), axis=0, dtype=np.float64) / wsum, 1e-4)
    ).astype(np.float32)

    mean_80 = (np.sum(weights * mel_80, axis=0, dtype=np.float64) / wsum).astype(np.float32)
    sq_80 = (np.sum(weights * (mel_80**2), axis=0, dtype=np.float64) / wsum).astype(np.float32)
    std_80 = np.sqrt(np.maximum(sq_80 - mean_80**2, 1e-4)).astype(np.float32)

    return np.concatenate([mean_40, std_40, pos_40, neg_40, drms_40, mean_80, std_80]).astype(
        np.float32
    )


def load_safetensors_weights(model_path: Path) -> list[np.ndarray]:
    raw = Path(model_path).read_bytes()
    (header_size,) = struct.unpack_from("<Q", raw, 0)
    header = json.loads(raw[8 : 8 + header_size].decode("utf-8"))
    weights = []
    for idx in range(10):
        entry = header[f"weight_{idx:03d}"]
        start, end = entry["data_offsets"]
        arr = (
            np.frombuffer(raw, dtype="<f4", offset=8 + header_size + start, count=(end - start) // 4)
            .reshape(entry["shape"])
            .copy()
        )
        weights.append(arr)
    return weights


def compute_bg_mag_48k(bg_wav_48k: np.ndarray) -> np.ndarray:
    """Compute 80th-percentile 48 kHz STFT magnitude profile after 85 Hz HPF."""
    filtered = apply_hpf_85(bg_wav_48k, sample_rate=SAMPLE_RATE_48K)
    if len(filtered) < WIN_48K:
        filtered = np.pad(filtered, (0, WIN_48K - len(filtered)))
    win960 = np.sin(np.pi * (np.arange(WIN_48K, dtype=np.float64) + 0.5) / WIN_48K).astype(
        np.float32
    )
    n_frames = 1 + (len(filtered) - WIN_48K) // HOP_48K
    idx = np.arange(WIN_48K)[None, :] + (np.arange(n_frames) * HOP_48K)[:, None]
    frames = filtered[idx] * win960[None, :]
    mags = np.abs(np.fft.rfft(frames, n=NFFT_48K)).astype(np.float32)
    return np.percentile(mags, 80, axis=0).astype(np.float32)


def build_profile(
    enroll_paths: list[Path],
    bg_path: Path | None,
    model_dir: Path,
    out_path: Path,
) -> Path:
    """Extract speaker embedding + model weights + optional bg profile into CVPVAD01 binary."""
    if not enroll_paths:
        raise ValueError("at least one enrollment audio path is required")

    model_dir = Path(model_dir)
    out_path = Path(out_path)
    weights = load_safetensors_weights(model_dir / "model.safetensors")
    w0, r0, b0, w1, r1, b1, wd, bd, wc, bc = weights

    with np.load(model_dir / "speaker_subspace.npz", allow_pickle=False) as sub_npz:
        sub = {k: sub_npz[k] for k in sub_npz.files}

    w40 = linear_to_mel_weight_matrix(MEL_BINS, SPEC_BINS_16K, 16000, 125.0, 7500.0)
    w80 = linear_to_mel_weight_matrix(80, SPEC_BINS_16K, 16000, 80.0, 7600.0)

    enroll_chunks = [load_audio(Path(p), target_sr=16000) for p in enroll_paths]
    enroll_wav = np.concatenate(enroll_chunks).astype(np.float32)

    m40 = compute_log_mel_16k(enroll_wav, w40)
    m80 = compute_log_mel_16k(enroll_wav, w80)
    e_th = float(np.asarray(sub["energy_threshold"]).reshape(-1)[0])
    mel_mean_v1 = np.asarray(sub["mel_mean_v1"], dtype=np.float32).reshape(MEL_BINS)
    mel_std_v1 = np.asarray(sub["mel_std_v1"], dtype=np.float32).reshape(MEL_BINS)
    mel_inv_std_v1 = (1.0 / np.maximum(mel_std_v1, 1e-5)).astype(np.float32)

    raw_360 = extract_360d_utterance_stats(m40, m80, mel_mean_v1, e_th)
    x_norm = (raw_360 - sub["feat_mean"]) / np.maximum(sub["feat_std"], 1e-5)
    emb = x_norm @ sub["proj_lda"]
    if "proj_bias" in sub:
        emb = emb + sub["proj_bias"]
    emb = (emb / max(float(np.linalg.norm(emb)), 1e-8)).astype(np.float32)

    w0_x = np.ascontiguousarray(w0[:MEL_BINS], dtype="<f4")
    b0_eff = np.ascontiguousarray(b0 + emb @ w0[MEL_BINS:], dtype="<f4")

    if bg_path is not None:
        bg_wav_48k = load_audio(Path(bg_path), target_sr=SAMPLE_RATE_48K)
        bg_mag_48k = compute_bg_mag_48k(bg_wav_48k)
        flags = 1
    else:
        bg_mag_48k = np.zeros(NFFT_48K // 2 + 1, dtype="<f4")
        flags = 0

    header = struct.pack(
        "<8s6I",
        PROFILE_MAGIC,
        PROFILE_VERSION,
        SAMPLE_RATE_48K,
        NFFT_48K,
        MEL_BINS,
        HIDDEN_DIM,
        flags,
    )
    payload_arrays = [
        mel_mean_v1,
        mel_inv_std_v1,
        w0_x,
        r0,
        b0_eff,
        w1,
        r1,
        b1,
        wd,
        bd,
        wc,
        bc,
        bg_mag_48k,
        w40,
    ]
    payload = b"".join(np.ascontiguousarray(arr, dtype="<f4").tobytes() for arr in payload_arrays)
    blob = header + payload

    out_path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    os.chmod(out_path.parent, 0o700)
    fd, tmp_name = tempfile.mkstemp(prefix=".pvad-profile-", dir=str(out_path.parent))
    try:
        with os.fdopen(fd, "wb") as fh:
            fh.write(blob)
        os.chmod(tmp_name, 0o600)
        os.replace(tmp_name, out_path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise
    return out_path


def read_profile(profile_path: Path) -> dict[str, np.ndarray]:
    raw = Path(profile_path).read_bytes()
    magic, ver, sr, nfft, mel_bins, hid, flags = struct.unpack_from("<8s6I", raw, 0)
    if magic != PROFILE_MAGIC or ver != PROFILE_VERSION or sr != SAMPLE_RATE_48K:
        raise ValueError(f"invalid CVPVAD01 header in {profile_path}")
    specs = [
        ("mel_mean_v1", (mel_bins,)),
        ("mel_inv_std_v1", (mel_bins,)),
        ("w0_x", (mel_bins, hid * 4)),
        ("r0", (hid, hid * 4)),
        ("b0_eff", (hid * 4,)),
        ("w1", (hid, hid * 4)),
        ("r1", (hid, hid * 4)),
        ("b1", (hid * 4,)),
        ("wd", (hid, hid)),
        ("bd", (hid,)),
        ("wc", (hid, 3)),
        ("bc", (3,)),
        ("bg_mag_48k", (nfft // 2 + 1,)),
        ("mel_weights_40", (SPEC_BINS_16K, mel_bins)),
    ]
    pos = 32
    out: dict[str, np.ndarray] = {"flags": np.array(flags, dtype=np.int32)}
    for name, shape in specs:
        cnt = int(np.prod(shape))
        out[name] = np.frombuffer(raw, dtype="<f4", offset=pos, count=cnt).reshape(shape).copy()
        pos += cnt * 4
    if pos != len(raw):
        raise ValueError(f"unexpected profile byte length: {len(raw)} != {pos}")
    return out


def run_pvad_48k(
    wav_48k: np.ndarray,
    profile_path: Path,
    *,
    open_th: float = 0.42,
    close_th: float = 0.24,
    hold_ms: float = 320.0,
    noise_supp: float = 1.35,
    noise_floor: float = 0.06,
) -> tuple[np.ndarray, np.ndarray]:
    """Reference Python streaming evaluation matching pvad_ladspa.c hop-by-hop.

    Mirrors the plugin's per-hop order: spectral denoiser (when the profile has a background
    reference and noise_supp > 0.001), features on the denoised audio, the -55 dBFS probability
    guard, smoothing, then the hysteresis/hold gate. The gate state matters for probabilities
    because the plugin only adapts its noise estimate while the gate is closed. Keyword
    defaults are the plugin's own fallbacks; pass the live chain's control values to match it.
    Returns (raw, smoothed) probability per 10 ms hop; smoothed equals the "Target Prob" port.
    """
    prof = read_profile(profile_path)
    open_th = float(np.clip(open_th, 0.05, 0.95))
    close_th = float(np.clip(close_th, 0.02, open_th))
    hold_frames = max(int(np.floor(float(np.clip(hold_ms, 0.0, 1500.0)) * 0.1 + 0.5)), 0)
    noise_supp = float(np.clip(noise_supp, 0.0, 3.0))
    noise_floor = np.float32(np.clip(noise_floor, 0.01, 1.0))
    has_bg = bool(int(prof["flags"]) & 1)
    denoise = has_bg and noise_supp > 0.001
    bg_ref = prof["bg_mag_48k"].astype(np.float32)
    cur_bg = bg_ref.copy()
    spec_gain = np.full(bg_ref.shape, 0.10 if has_bg else 1.0, dtype=np.float32)
    gate_open = False
    hang = 0
    x = np.asarray(wav_48k, dtype=np.float32).reshape(-1)
    n_hops = len(x) // HOP_48K
    if n_hops == 0:
        return np.zeros(0, dtype=np.float32), np.zeros(0, dtype=np.float32)

    win960 = np.sin(np.pi * (np.arange(WIN_48K, dtype=np.float64) + 0.5) / WIN_48K).astype(
        np.float32
    )
    hann400 = (0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(400, dtype=np.float64) / 400.0)).astype(
        np.float32
    )
    taps = design_fir_48k_to_16k().astype(np.float64)

    in_ring = np.zeros(WIN_48K, dtype=np.float32)
    ola_tail = np.zeros(HOP_48K, dtype=np.float32)
    fir_hist = np.zeros(14, dtype=np.float64)
    pvad_pre = np.zeros(400, dtype=np.float32)
    prev_16k = 0.0

    h0 = np.zeros(HIDDEN_DIM, dtype=np.float32)
    c0 = np.zeros(HIDDEN_DIM, dtype=np.float32)
    h1 = np.zeros(HIDDEN_DIM, dtype=np.float32)
    c1 = np.zeros(HIDDEN_DIM, dtype=np.float32)

    mel_mean = prof["mel_mean_v1"]
    mel_inv_std = prof["mel_inv_std_v1"]
    w0_x = prof["w0_x"]
    r0 = prof["r0"]
    b0_eff = prof["b0_eff"]
    w1 = prof["w1"]
    r1 = prof["r1"]
    b1 = prof["b1"]
    wd = prof["wd"]
    bd = prof["bd"]
    wc = prof["wc"]
    bc = prof["bc"]
    w40 = prof["mel_weights_40"]

    raw_probs = np.empty(n_hops, dtype=np.float32)
    smooth_probs = np.empty(n_hops, dtype=np.float32)
    p_smooth = 0.0

    for hop_idx in range(n_hops):
        blk = x[hop_idx * HOP_48K : (hop_idx + 1) * HOP_48K]
        in_ring[:HOP_48K] = in_ring[HOP_48K:]
        in_ring[HOP_48K:] = blk

        spec = np.fft.rfft(in_ring * win960, n=NFFT_48K)
        if denoise:
            mag = np.abs(spec).astype(np.float32)
            if not gate_open:
                tracked = np.where(mag < cur_bg, 0.90 * cur_bg + 0.10 * mag, 0.992 * cur_bg + 0.008 * mag)
                tracked = np.clip(tracked, 0.45 * bg_ref, 1.25 * bg_ref)
                cur_bg = np.where(mag > 0.10 * bg_ref, tracked, cur_bg).astype(np.float32)
            g = np.maximum(1.0 - noise_supp * (cur_bg / np.maximum(mag, 1e-8)), noise_floor)
            spec_gain = (0.60 * spec_gain + 0.40 * g).astype(np.float32)
            spec = spec * spec_gain
        ifft = np.fft.irfft(spec, n=NFFT_48K)[:WIN_48K].astype(np.float32) * win960
        den48 = ola_tail + ifft[:HOP_48K]
        ola_tail = ifft[HOP_48K:]

        work = np.concatenate([fir_hist, den48.astype(np.float64)])
        fir_hist = den48[-14:].astype(np.float64)
        den16 = np.empty(160, dtype=np.float32)
        for i in range(160):
            s = i * 3
            den16[i] = np.float32(np.dot(work[s : s + 15], taps))

        pre16 = np.empty(160, dtype=np.float32)
        for i in range(160):
            cur = float(den16[i])
            pre16[i] = np.float32(cur - 0.97 * prev_16k)
            prev_16k = cur
        pvad_pre[:240] = pvad_pre[160:]
        pvad_pre[240:] = pre16

        mag16 = np.abs(np.fft.rfft(pvad_pre * hann400, n=NFFT_16K)).astype(np.float32)
        feat = (np.log(mag16 @ w40 + 1e-6) - mel_mean) * mel_inv_std

        g0 = feat @ w0_x + h0 @ r0 + b0_eff
        ig, fg, cand, og = g0.reshape(4, HIDDEN_DIM)
        ig = 1.0 / (1.0 + np.exp(-ig))
        fg = 1.0 / (1.0 + np.exp(-fg))
        og = 1.0 / (1.0 + np.exp(-og))
        c0 = fg * c0 + ig * np.tanh(cand)
        h0 = og * np.tanh(c0)

        g1 = h0 @ w1 + h1 @ r1 + b1
        ig, fg, cand, og = g1.reshape(4, HIDDEN_DIM)
        ig = 1.0 / (1.0 + np.exp(-ig))
        fg = 1.0 / (1.0 + np.exp(-fg))
        og = 1.0 / (1.0 + np.exp(-og))
        c1 = fg * c1 + ig * np.tanh(cand)
        h1 = og * np.tanh(c1)

        logits = np.maximum(h1 @ wd + bd, 0.0) @ wc + bc
        ex = np.exp(logits - np.max(logits))
        p_tss = float(ex[0] / np.sum(ex))

        den_rms = float(np.sqrt(np.mean(np.square(den48, dtype=np.float64))))
        if den_rms < 0.00178:
            p_tss *= den_rms / 0.00178

        if p_tss > p_smooth:
            p_smooth = 0.55 * p_tss + 0.45 * p_smooth
        else:
            p_smooth = 0.35 * p_tss + 0.65 * p_smooth

        if p_smooth >= open_th:
            gate_open = True
            hang = hold_frames
        elif gate_open:
            if p_smooth >= close_th:
                hang = hold_frames
            elif hang > 0:
                hang -= 1
            else:
                gate_open = False

        raw_probs[hop_idx] = p_tss
        smooth_probs[hop_idx] = p_smooth

    return raw_probs, smooth_probs


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build Clean Voice PVAD01 binary profile.")
    parser.add_argument("--enroll", nargs="+", required=True, type=Path, help="Enrollment WAV/audio files")
    parser.add_argument("--bg", type=Path, default=None, help="Optional high-load background noise WAV")
    parser.add_argument("--model-dir", type=Path, default=DEFAULT_MODEL_DIR, help="PVAD model directory")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT_PATH, help="Output CVPVAD01 binary path")
    args = parser.parse_args(argv)

    out_file = build_profile(
        enroll_paths=args.enroll,
        bg_path=args.bg,
        model_dir=args.model_dir,
        out_path=args.out,
    )
    print(f"Wrote {out_file} ({out_file.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
