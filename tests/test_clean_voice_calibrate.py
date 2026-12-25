import importlib.util
from pathlib import Path
import re
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]


def module():
    spec = importlib.util.spec_from_file_location('clean_voice_calibrate', ROOT / 'scripts/clean-voice-calibrate.py')
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


class CalibrateTest(unittest.TestCase):
    def test_hop_levels_are_per_10ms(self):
        m = module()
        levels = m.hop_levels_db(np.ones(480 * 5, dtype=np.float32) * 0.1)
        self.assertEqual(len(levels), 5)
        self.assertAlmostEqual(float(levels[0]), 20 * np.log10(0.1), places=3)

    def test_speech_hops_follow_voice_band_energy_above_background(self):
        m = module()
        rng = np.random.default_rng(0)
        bg = rng.normal(0, 0.001, 48000 * 2).astype(np.float32)
        t = np.arange(48000 * 2) / 48000
        tone = np.sin(2 * np.pi * 1000 * t).astype(np.float32) * 0.2
        audio = bg.copy()
        audio[48000:] += tone[48000:]
        n_hops = 200
        mask = m.speech_hops(audio, bg, n_hops)
        self.assertEqual(len(mask), n_hops)
        self.assertLess(mask[:50].mean(), 0.2)
        self.assertTrue(mask[120:].all())

    def test_summary_reports_share_below_live_thresholds(self):
        m = module()
        s = m.summarize([0.1, 0.3, 0.5, 0.9])
        self.assertEqual(s['hops'], 4)
        self.assertEqual(s['below_live_open'], 0.5)
        self.assertEqual(s['below_live_close'], 0.25)
        self.assertEqual(m.summarize([]), {'hops': 0})

    def test_recommendation_keeps_95_percent_of_own_speech_open(self):
        m = module()
        probs = np.linspace(0.0, 1.0, 101)
        rec = m.recommend(probs)
        self.assertAlmostEqual(rec['open'], 0.05, places=3)
        self.assertLessEqual(rec['close'], rec['open'])
        with self.assertRaises(ValueError):
            m.recommend(np.array([]))

    def test_live_probs_apply_hpf_and_pass_live_chain_controls(self):
        m = module()
        calls = {}

        class FakeEnroll:
            @staticmethod
            def apply_hpf_85(audio):
                calls['hpf'] = True
                return audio * 2

            @staticmethod
            def run_pvad_48k(audio, profile, **kw):
                calls['audio'] = audio
                calls['kw'] = kw
                return np.zeros(1), np.ones(1)

        smooth = m.live_probs(FakeEnroll, np.ones(4, dtype=np.float32), Path('p.bin'))
        self.assertTrue(calls['hpf'])
        np.testing.assert_array_equal(calls['audio'], np.full(4, 2.0))
        self.assertEqual(calls['kw'], {
            'open_th': m.LIVE_OPEN, 'close_th': m.LIVE_CLOSE, 'hold_ms': m.LIVE_HOLD_MS,
            'noise_supp': m.LIVE_NOISE_SUPP, 'noise_floor': m.LIVE_NOISE_FLOOR,
        })
        np.testing.assert_array_equal(smooth, np.ones(1))

    def test_live_controls_match_filter_chain_conf(self):
        m = module()
        conf = (ROOT / 'pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf').read_text()
        for port, value in [('Open Threshold', m.LIVE_OPEN), ('Close Threshold', m.LIVE_CLOSE),
                            ('Hold \\(ms\\)', m.LIVE_HOLD_MS), ('Noise Suppression', m.LIVE_NOISE_SUPP),
                            ('Noise Floor', m.LIVE_NOISE_FLOOR)]:
            found = re.search(rf'"{port}"\s*=\s*([0-9.]+)', conf)
            self.assertIsNotNone(found, port)
            self.assertAlmostEqual(float(found.group(1)), value, places=4, msg=port)

    def test_auc_separates_speech_from_background(self):
        m = module()
        self.assertAlmostEqual(m.auc([0.6, 0.7, 0.8], [0.1, 0.2, 0.3]), 1.0)
        self.assertAlmostEqual(m.auc([0.5, 0.5], [0.5, 0.5]), 0.5)
        self.assertAlmostEqual(m.auc([0.1, 0.2], [0.6, 0.7]), 0.0)

    def test_recommendation_is_withheld_when_background_would_open_the_gate(self):
        m = module()
        speech = np.linspace(0.3, 0.7, 101)
        overlapping_bg = np.linspace(0.3, 0.6, 101)
        rec = m.recommend(speech, overlapping_bg)
        self.assertFalse(rec['usable'])
        self.assertNotIn('open', rec)
        self.assertNotIn('close', rec)
        self.assertIn('background', rec['reason'])

    def test_recommendation_is_usable_when_background_stays_below(self):
        m = module()
        speech = np.linspace(0.5, 0.9, 101)
        quiet_bg = np.linspace(0.0, 0.2, 101)
        rec = m.recommend(speech, quiet_bg)
        self.assertTrue(rec['usable'])
        self.assertAlmostEqual(rec['open'], 0.52, places=3)
        self.assertEqual(rec['background_above_open'], 0.0)

    def test_background_summary_reports_gate_open_share(self):
        m = module()
        s = m.background_summary([0.1, 0.3, 0.5, 0.9])
        self.assertEqual(s['hops'], 4)
        self.assertEqual(s['above_live_open'], 0.5)
        self.assertEqual(s['above_live_close'], 0.75)


if __name__ == '__main__':
    unittest.main()
