#!/usr/bin/env python3
"""Capture and score local own-voice enrollment, without changing the live filter."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import wave

import numpy as np

RATE = 16000
CONDITIONS = ('normal-laptop', 'normal-away', 'whisper-laptop', 'whisper-away')
REPO = Path(__file__).resolve().parent.parent


def private_root():
    root = Path.home() / '.local/state/clean-voice-mic/offline-enrollment'
    if root.is_symlink():
        raise ValueError('private directory must not be a symlink')
    root.mkdir(mode=0o700, parents=True, exist_ok=True)
    if root.resolve().is_relative_to(REPO) or root.stat().st_uid != os.getuid():
        raise ValueError('private directory must be owned by you and outside the repository')
    os.chmod(root, 0o700)
    return root


def capture_path(root, split, profile, facing, take):
    if split not in ('enroll', 'heldout') or profile not in ('normal', 'whisper') or facing not in ('laptop', 'away'):
        raise ValueError('invalid capture condition')
    if not re.fullmatch(r'[A-Za-z0-9_-]+', take):
        raise ValueError('take must contain only letters, numbers, underscores or hyphens')
    path = root / f'{split}-{profile}-{facing}-{take}.wav'
    if path.exists() or path.is_symlink():
        raise FileExistsError(f'refusing to overwrite {path}')
    return path


def validate_source(dump, source):
    for node in json.loads(dump):
        props = node.get('info', {}).get('props', {})
        if (node.get('type') == 'PipeWire:Interface:Node' and source.startswith('alsa_input.')
                and props.get('node.name') == source and props.get('media.class') == 'Audio/Source'
                and not props.get('filter.smart')):
            return source
    raise ValueError('source must be an existing physical alsa_input Audio/Source')


def speech_windows(audio, regions):
    size, hop = int(1.5 * RATE), RATE // 2
    for start in range(0, len(audio) - size + 1, hop):
        end = start + size
        overlap = sum(max(0, min(end, b) - max(start, a)) for a, b in regions)
        if overlap == 0:
            continue
        window = np.asarray(audio[start:end], dtype=np.float32)
        rms = float(np.sqrt(np.mean(window ** 2)))
        if rms > 1e-8:
            yield window * (10 ** (-26 / 20) / rms)


def unit(vector):
    vector = np.asarray(vector, dtype=np.float64).reshape(-1)
    norm = np.linalg.norm(vector)
    if not np.isfinite(norm) or norm < 1e-12:
        raise ValueError('invalid embedding')
    return vector / norm


def make_profiles(enroll):
    result = {}
    for name in ('normal', 'whisper'):
        if not enroll.get(name):
            raise ValueError(f'no speech windows for {name}')
        vectors = np.stack([unit(v) for v in enroll[name]])
        result[name] = {'mean': unit(vectors.mean(axis=0)), 'std': vectors.std(axis=0)}
    return result


def score_heldout(profiles, heldout):
    scores_by_profile = {'normal': [], 'whisper': []}
    conditions = {}
    for condition, vectors in heldout.items():
        profile = condition.split('-')[0]
        if not vectors:
            raise ValueError(f'no speech windows for heldout {condition}')
        scores = [{name: float(np.clip(np.dot(unit(v), p['mean']), -1, 1))
                   for name, p in profiles.items()} for v in vectors]
        scores_by_profile[profile].extend(s[profile] for s in scores)
        conditions[condition] = {'max_scores': [max(s.values()) for s in scores], 'profile_scores': scores}
    if any(not scores for scores in scores_by_profile.values()):
        raise ValueError('heldout normal and whisper speech are both required')
    thresholds = {name: float(np.quantile(scores, 0.05, method='lower'))
                  for name, scores in scores_by_profile.items()}
    for item in conditions.values():
        item['accepted'] = sum(any(score[name] >= thresholds[name] for name in thresholds)
                               for score in item['profile_scores'])
        item['windows'] = len(item['profile_scores'])
    return {'thresholds': thresholds, 'conditions': conditions}


def read_wav(path):
    with wave.open(str(path), 'rb') as wav:
        if (wav.getframerate(), wav.getnchannels(), wav.getsampwidth()) != (RATE, 1, 2):
            raise ValueError(f'{path}: expected 16 kHz mono PCM16 WAV')
        samples = np.frombuffer(wav.readframes(wav.getnframes()), dtype='<i2').astype(np.float32) / 32768
    return samples


def capture(args, root):
    if not 1 <= args.seconds <= 120:
        raise ValueError('duration must be 1–120 seconds')
    dump = subprocess.check_output(['pw-dump'], text=True)
    validate_source(dump, args.source)
    path = capture_path(root, args.split, args.profile, args.facing, args.take)
    # Reserve the path before starting pw-record; 0700 directory prevents other users replacing it.
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    os.close(fd)
    try:
        print(f'Recording {args.split} {args.profile}/{args.facing} for {args.seconds}s from {args.source}; speak now.', flush=True)
        subprocess.run(['pw-record', '--target', args.source, '--rate', str(RATE), '--channels', '1',
                        '--format', 's16', '--sample-count', str(args.seconds * RATE), str(path)], check=True)
        audio = read_wav(path)
        if len(audio) != args.seconds * RATE:
            raise ValueError('recording has an unexpected duration')
    except BaseException:
        path.unlink(missing_ok=True)
        raise
    print(f'Saved: {path}')


def score(args, root):
    model_path = args.model.resolve(strict=True)
    if not model_path.is_dir():
        raise ValueError('model must be a local SpeechBrain model directory')
    files = {(split, condition): sorted(root.glob(f'{split}-{condition}-*.wav'))
             for split in ('enroll', 'heldout') for condition in CONDITIONS}
    missing = [f'{split}/{condition}' for (split, condition), paths in files.items() if not paths]
    if missing:
        raise ValueError('missing recordings: ' + ', '.join(missing))
    os.environ['HF_HUB_OFFLINE'] = '1'
    os.environ['TRANSFORMERS_OFFLINE'] = '1'
    import torch
    from silero_vad import load_silero_vad, get_speech_timestamps
    from speechbrain.inference.classifiers import EncoderClassifier
    from speechbrain.utils.fetching import FetchConfig, LocalStrategy
    torch.set_num_threads(1)
    vad = load_silero_vad()
    classifier = EncoderClassifier.from_hparams(source=str(model_path), savedir=str(model_path),
                                                 run_opts={'device': 'cpu'},
                                                 fetch_config=FetchConfig(allow_network=False),
                                                 local_strategy=LocalStrategy.NO_LINK)
    embeddings = {}
    for key, paths in files.items():
        vectors = []
        for path in paths:
            audio = read_wav(path)
            regions = get_speech_timestamps(torch.from_numpy(audio), vad, sampling_rate=RATE)
            for window in speech_windows(audio, [(r['start'], r['end']) for r in regions]):
                with torch.no_grad():
                    vectors.append(classifier.encode_batch(torch.from_numpy(window).unsqueeze(0)).cpu().numpy().reshape(-1))
        if not vectors:
            raise ValueError(f'no speech detected in {key[0]}/{key[1]}')
        embeddings[key] = vectors
    enroll = {p: sum((embeddings['enroll', c] for c in CONDITIONS if c.startswith(p + '-')), [])
              for p in ('normal', 'whisper')}
    profiles = make_profiles(enroll)
    report = score_heldout(profiles, {c: embeddings['heldout', c] for c in CONDITIONS})
    report['profiles'] = {name: {k: v.tolist() for k, v in profile.items()} for name, profile in profiles.items()}
    report['note'] = 'Own-voice calibration only; roommate false acceptance and generalization are unmeasured.'
    out = root / f'scores-{args.name}.json'
    if not re.fullmatch(r'[A-Za-z0-9_-]+', args.name):
        raise ValueError('name must contain only letters, numbers, underscores or hyphens')
    fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    with os.fdopen(fd, 'w') as stream:
        json.dump(report, stream, indent=2, allow_nan=False)
        stream.write('\n')
    for condition, data in report['conditions'].items():
        print(f"{condition}: {data['accepted']}/{data['windows']} accepted (calibration data)")
    print(f'Thresholds: {report["thresholds"]}\nSaved: {out}\n{report["note"]}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    cap = sub.add_parser('capture', help='record one raw physical microphone take')
    cap.add_argument('--source', required=True, help='explicit physical alsa_input node name from pw-dump')
    cap.add_argument('--split', choices=('enroll', 'heldout'), required=True)
    cap.add_argument('--profile', choices=('normal', 'whisper'), required=True)
    cap.add_argument('--facing', choices=('laptop', 'away'), required=True)
    cap.add_argument('--take', required=True)
    cap.add_argument('--seconds', type=int, default=60)
    sc = sub.add_parser('score', help='compute profiles and score held-out takes locally')
    sc.add_argument('--model', type=Path, required=True, help='local SpeechBrain ECAPA model directory')
    sc.add_argument('--name', required=True, help='unique report name')
    args = parser.parse_args()
    try:
        root = private_root()
        capture(args, root) if args.command == 'capture' else score(args, root)
    except (ValueError, OSError, ImportError, subprocess.CalledProcessError, wave.Error) as exc:
        print(f'error: {exc}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
