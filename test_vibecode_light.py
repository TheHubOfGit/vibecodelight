import sys
import types
import unittest

sys.modules.setdefault("hid", types.SimpleNamespace())

import vibecode_light


class VibeCodeLightTests(unittest.TestCase):
    def test_switch_vibration_is_brief_but_perceptible(self):
        self.assertEqual(vibecode_light.SWITCH_VIBRATION_SECONDS, 0.1)
        self.assertEqual(vibecode_light.SWITCH_VIBRATION_STRENGTH, 0xFF)

    def test_color_switch_report_preserves_x02_rgb_and_adds_byte6_rumble(self):
        reports, previous_color, rumble_until = vibecode_light.make_status_reports(
            color=(0, 255, 0),
            previous_color=(255, 0, 0),
            now=10.0,
            rumble_until=0.0,
        )

        self.assertEqual(len(reports), 1)
        self.assertEqual(reports[0][0], 0x02)
        self.assertEqual(reports[0][1:5], [0x00, 0, 255, 0])
        self.assertEqual(reports[0][5:7], [0x00, 0xFF])
        self.assertTrue(all(len(report) == 49 for report in reports))
        self.assertEqual(previous_color, (0, 255, 0))
        self.assertAlmostEqual(rumble_until, 10.0 + vibecode_light.SWITCH_VIBRATION_SECONDS)

    def test_same_color_report_does_not_restart_rumble(self):
        reports, previous_color, rumble_until = vibecode_light.make_status_reports(
            color=(255, 255, 0),
            previous_color=(255, 255, 0),
            now=10.0,
            rumble_until=0.0,
        )

        self.assertEqual(reports[0][1:5], [0x00, 255, 255, 0])
        self.assertEqual(reports[0][5:7], [0x00, 0x00])
        self.assertEqual(previous_color, (255, 255, 0))
        self.assertEqual(rumble_until, 0.0)


if __name__ == "__main__":
    unittest.main()
