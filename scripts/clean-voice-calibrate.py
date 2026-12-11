#!/usr/bin/env python3
"""Calibrate the live Personal VAD gate on the owner's own takes, without touching the live profile.

It builds a candidate CVPVAD01 profile from the enrollment takes, then runs the same streaming reference
as the C plugin (run_pvad_48k, with the 85 Hz HPF and the live chain's controls) over the held-out takes
and over the background take. The background share above Open Threshold and the speech-vs-background
AUC show whether the gate can close at all; a high speech share alone does not. The gate compares its smoothed probability with
"Open Threshold" / "Close Threshold", so these numbers can be mapped onto the chain's controls directly.

Limits: only own-voice data is available, so false accepts for roommates are not measured.
Nothing is applied to the live chain; the report is a recommendation for you to read and decide on.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import sys

import numpy as np

REPO = Path(__file__).resolve().parent.parent
ENROLL_DIR = Path.home() / ".local/state/clean-voice-mic/offline-enrollment"
MODEL_DIR = Path.home() / ".local/state/clean-voice-mic/models/personal-vad-v1-et-wpl"
# Must match pvad_gate in pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf (tested).
LIVE_OPEN, LIVE_CLOSE = 0.35, 0.20
LIVE_HOLD_MS = 320.0
LIVE_NOISE_SUPP = 1.25
LIVE_NOISE_FLOOR = 0.06
HOP = 480  # 10 ms at 48 kHz, same as the plugin
WARMUP_HOPS = 50  # first 0.5 s: LSTM and noise estimate settling
SPEECH_MARGIN_DB = 12.0  # a hop counts as speech when it is this far above the background level


def load_enroll_module():
    spec = importlib.util.spec_from_file_location('clean_voice_enroll', REPO / 'scripts/clean-voice-enroll.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def hop_levels_db(audio):
    """RMS in dB per 10 ms hop."""
    n = len(audio) // HOP
    frames = np.asarray(audio[: n * HOP], dtype=np.float64).reshape(n, HOP)
    rms = np.sqrt(np.mean(frames ** 2, axis=1))
    return 20 * np.log10(np.maximum(rms, 1e-9))


def voice_band_db(audio, win=4800):
    """Voice-band (300-3400 Hz) energy in dB per 100 ms frame. Broadband hop RMS cannot separate
    speech from this room's fan noise, so the voice band is used instead."""
    n = len(audio) // win
    frames = np.asarray(audio[: n * win], dtype=np.float64).reshape(n, win) * np.hanning(win)
    power = np.abs(np.fft.rfft(frames, axis=1)) ** 2
    freqs = np.fft.rfftfreq(win, 1 / 48000)
    band = (freqs >= 300) & (freqs < 3400)
    return 10 * np.log10(power[:, band].sum(axis=1) + 1e-12)


def speech_hops(audio, background_audio, n_hops):
    """Mask over 10 ms hops: a 100 ms frame is speech when its voice-band energy is above the
    background's 95th percentile plus 3 dB. Each frame covers 10 hops."""
    bg_db = voice_band_db(background_audio)
    threshold = float(np.quantile(bg_db, 0.95)) + 3.0
    frame_db = voice_band_db(audio)
    frame_mask = frame_db > threshold
    hop_mask = np.repeat(frame_mask, 10)
    if len(hop_mask) < n_hops:
        hop_mask = np.concatenate([hop_mask, np.zeros(n_hops - len(hop_mask), dtype=bool)])
    return hop_mask[:n_hops]


def live_probs(enroll, audio, profile):
    """Smoothed per-hop probability as the live chain computes it: HPF 85 Hz, then the plugin
    with its live controls (the denoiser and gate state feed back into the features)."""
    _, smooth = enroll.run_pvad_48k(
        enroll.apply_hpf_85(audio), profile,
        open_th=LIVE_OPEN, close_th=LIVE_CLOSE, hold_ms=LIVE_HOLD_MS,
        noise_supp=LIVE_NOISE_SUPP, noise_floor=LIVE_NOISE_FLOOR,
    )
    return smooth


def auc(positive, negative):
    """Probability that a random speech hop scores above a random background hop (ties count half)."""
    pos = np.asarray(positive, dtype=np.float64)
    neg = np.asarray(negative, dtype=np.float64)
    if pos.size == 0 or neg.size == 0:
        raise ValueError('auc needs both speech and background hops')
    greater = (pos[:, None] > neg[None, :]).sum()
    ties = (pos[:, None] == neg[None, :]).sum()
    return float((greater + 0.5 * ties) / (pos.size * neg.size))


def background_summary(values):
    """Share of background-only hops that would open or hold the live gate."""
    values = np.asarray(values, dtype=np.float64)
    if values.size == 0:
        return {'hops': 0}
    return {
        'hops': int(values.size),
        'p50': round(float(np.quantile(values, 0.50)), 4),
        'p95': round(float(np.quantile(values, 0.95)), 4),
        'above_live_open': round(float(np.mean(values >= LIVE_OPEN)), 4),
        'above_live_close': round(float(np.mean(values >= LIVE_CLOSE)), 4),
    }


def summarize(values):
    values = np.asarray(values, dtype=np.float64)
    if values.size == 0:
        return {'hops': 0}
    return {
        'hops': int(values.size),
        'p05': round(float(np.quantile(values, 0.05)), 4),
        'p10': round(float(np.quantile(values, 0.10)), 4),
        'p50': round(float(np.quantile(values, 0.50)), 4),
        'below_live_open': round(float(np.mean(values < LIVE_OPEN)), 4),
        'below_live_close': round(float(np.mean(values < LIVE_CLOSE)), 4),
    }


MAX_BACKGROUND_OPEN = 0.20  # a usable gate opens on at most this share of background-only hops
MIN_AUC = 0.75  # below this the gate cannot tell own speech from the room


def recommend(all_speech_probs, background_probs=None):
    """Open threshold that keeps 95% of own-voice speech hops above the gate (5th percentile).
    With background_probs, the recommendation is withheld (usable False, no thresholds) when the
    background would open the gate too often or speech and background overlap too much."""
    if len(all_speech_probs) == 0:
        raise ValueError('no own-voice speech hops found in held-out takes')
    open_th = float(np.quantile(all_speech_probs, 0.05))
    open_th = min(max(open_th, 0.05), 0.95)
    close_th = min(open_th, max(0.02, open_th * LIVE_CLOSE / LIVE_OPEN))
    note = 'Recommendation only. Not applied. Roommate false accepts are not measured.'
    if background_probs is None:
        return {'open': round(open_th, 3), 'close': round(close_th, 3), 'note': note}
    bg = np.asarray(background_probs, dtype=np.float64)
    bg_open = float(np.mean(bg >= open_th))
    separation = auc(all_speech_probs, bg)
    if bg_open > MAX_BACKGROUND_OPEN or separation < MIN_AUC:
        return {'usable': False, 'background_above_open': round(bg_open, 4), 'auc': round(separation, 4),
                'reason': (f'background would open the gate on {bg_open:.0%} of hops at {open_th:.2f} '
                           f'(limit {MAX_BACKGROUND_OPEN:.0%}); speech-vs-background AUC is {separation:.2f} '
                           f'(minimum {MIN_AUC}); no threshold keeps own speech and closes on the room'),
                'note': note}
    return {'usable': True, 'open': round(open_th, 3), 'close': round(close_th, 3),
            'background_above_open': round(bg_open, 4), 'auc': round(separation, 4), 'note': note}


def run(args):
    enroll = load_enroll_module()
    enroll_paths = sorted(args.dir.glob('enroll-*.wav'))
    heldout_paths = sorted(args.dir.glob('heldout-*.wav'))
    bg_paths = sorted(args.dir.glob('background-*.wav'))
    if len(enroll_paths) < 2 or not heldout_paths or not bg_paths:
        raise ValueError('need enroll takes, held-out takes and a background take')
    if not re.fullmatch(r'[A-Za-z0-9_-]+', args.name):
        raise ValueError('name must contain only letters, numbers, underscores or hyphens')

    candidate = args.dir / f'candidate-{args.name}.bin'
    enroll.build_profile(enroll_paths, bg_paths[0], args.model_dir, candidate)

    bg = enroll.load_audio(bg_paths[0], target_sr=48000)

    report = {'profile': candidate.name, 'background_voice_band_p95_db': round(float(np.quantile(voice_band_db(bg), 0.95)), 2),
              'conditions': {}}
    speech_all = []
    for path in heldout_paths:
        condition = path.stem.replace('heldout-', '').rsplit('-', 1)[0]
        audio = enroll.load_audio(path, target_sr=48000)
        smooth = live_probs(enroll, audio, candidate)
        mask = speech_hops(audio, bg, len(smooth))
        mask[:WARMUP_HOPS] = False
        speech = smooth[mask]
        speech_all.extend(speech.tolist())
        report['conditions'].setdefault(condition, {})[path.name] = summarize(speech)

    bg_probs = live_probs(enroll, bg, candidate)[WARMUP_HOPS:]
    report['background_summary'] = background_summary(bg_probs)
    report['speech_summary'] = summarize(speech_all)
    report['speech_vs_background_auc'] = round(auc(speech_all, bg_probs), 4)
    report['recommendation'] = recommend(np.asarray(speech_all), bg_probs)
    out = args.dir / f'calibration-{args.name}.json'
    fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    with os.fdopen(fd, 'w') as stream:
        json.dump(report, stream, indent=2, ensure_ascii=False)
        stream.write('\n')
    print(json.dumps(report['speech_summary'], ensure_ascii=False))
    print(f"Background: {json.dumps(report['background_summary'], ensure_ascii=False)}")
    print(f"Speech vs background AUC: {report['speech_vs_background_auc']}")
    print(f"Recommendation: {report['recommendation']}")
    print(f'Saved: {out}')
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dir', type=Path, default=ENROLL_DIR)
    parser.add_argument('--model-dir', type=Path, default=MODEL_DIR)
    parser.add_argument('--name', required=True, help='report name, e.g. session1')
    args = parser.parse_args(argv)
    try:
        return run(args)
    except (ValueError, OSError) as exc:
        print(f'error: {exc}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
