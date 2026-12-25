import importlib.util
import json
import os
from pathlib import Path
import tempfile
import types
import wave
import unittest
from unittest.mock import patch

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/clean-voice-offline.py'


def module():
    spec = importlib.util.spec_from_file_location('clean_voice_offline', SCRIPT)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


class OfflineEnrollmentTest(unittest.TestCase):
    def test_source_must_be_real_alsa_source(self):
        m = module()
        nodes = [{'type': 'PipeWire:Interface:Node', 'info': {'props': {
            'node.name': 'alsa_input.usb', 'media.class': 'Audio/Source'}}}]
        self.assertEqual(m.validate_source(json.dumps(nodes), 'alsa_input.usb'), 'alsa_input.usb')
        with self.assertRaises(ValueError):
            m.validate_source(json.dumps(nodes), 'clean_voice_mic')

    def test_windows_skip_silence_and_normalize(self):
        m = module()
        signal = np.ones(32000, dtype=np.float32) * 0.01
        windows = list(m.speech_windows(signal, [(8000, 24000)]))
        self.assertEqual(len(windows), 2)
        self.assertAlmostEqual(float(np.sqrt(np.mean(windows[0] ** 2))), 10 ** (-26 / 20), places=5)
        self.assertEqual(list(m.speech_windows(np.zeros(32000), [])), [])

    def test_profiles_and_heldout_thresholds(self):
        m = module()
        enroll = {'normal': [np.array([1., 0.]), np.array([1., 0.])],
                  'whisper': [np.array([0., 1.]), np.array([0., 1.])]}
        profiles = m.make_profiles(enroll)
        report = m.score_heldout(profiles, {'normal-laptop': [np.array([1., 0.])],
                                           'whisper-away': [np.array([0., 1.])]})
        self.assertEqual(report['conditions']['normal-laptop']['max_scores'], [1.0])
        self.assertEqual(report['conditions']['whisper-away']['max_scores'], [1.0])
        self.assertEqual(report['thresholds'], {'normal': 1.0, 'whisper': 1.0})
        self.assertEqual(profiles['normal']['std'].tolist(), [0., 0.])

    def test_capture_targets_validated_source_without_changing_filter(self):
        m = module()
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            args = types.SimpleNamespace(seconds=2, source='alsa_input.usb', split='enroll',
                                         profile='whisper', facing='away', take='a')
            dump = json.dumps([{'type': 'PipeWire:Interface:Node', 'info': {'props': {
                'node.name': args.source, 'media.class': 'Audio/Source'}}}])
            calls = []
            def record(command, check):
                calls.append(command)
                with wave.open(command[-1], 'wb') as wav:
                    wav.setparams((1, 2, 16000, 0, 'NONE', 'not compressed'))
                    wav.writeframes(bytes(2 * 2 * 16000))
            with patch.object(m.subprocess, 'check_output', return_value=dump), \
                    patch.object(m.subprocess, 'run', side_effect=record):
                m.capture(args, root)
            self.assertEqual(calls[0][:3], ['pw-record', '--target', args.source])
            self.assertEqual(len(calls), 1)
            self.assertEqual((root / 'enroll-whisper-away-a.wav').stat().st_mode & 0o777, 0o600)

    def test_score_requires_all_four_conditions_in_both_splits(self):
        m = module()
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            args = types.SimpleNamespace(model=root, name='session')
            with self.assertRaisesRegex(ValueError, 'missing recordings:.*heldout/whisper-away'):
                m.score(args, root)
            self.assertEqual(list(root.iterdir()), [])

    def test_capture_failure_removes_partial_recording(self):
        m = module()
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            args = types.SimpleNamespace(seconds=2, source='alsa_input.usb', split='heldout',
                                         profile='normal', facing='laptop', take='a')
            dump = json.dumps([{'type': 'PipeWire:Interface:Node', 'info': {'props': {
                'node.name': args.source, 'media.class': 'Audio/Source'}}}])
            with patch.object(m.subprocess, 'check_output', return_value=dump), \
                    patch.object(m.subprocess, 'run', side_effect=OSError('capture failed')):
                with self.assertRaises(OSError):
                    m.capture(args, root)
            self.assertEqual(list(root.iterdir()), [])

    def test_private_directory_and_no_overwrite(self):
        m = module()
        with tempfile.TemporaryDirectory() as tmp:
            with patch.dict(os.environ, {'HOME': tmp}):
                root = m.private_root()
                self.assertEqual(root.stat().st_mode & 0o777, 0o700)
                path = m.capture_path(root, 'enroll', 'normal', 'laptop', 'one')
                path.write_text('existing')
                with self.assertRaises(FileExistsError):
                    m.capture_path(root, 'enroll', 'normal', 'laptop', 'one')
                with self.assertRaises(ValueError):
                    m.capture_path(root, 'enroll', 'normal', 'laptop', '../escape')


if __name__ == '__main__':
    unittest.main()
