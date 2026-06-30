import sys
import types
import unittest

sys.modules.setdefault("hid", types.SimpleNamespace())

import usb_motion_probe


class UsbMotionProbeTests(unittest.TestCase):
    def test_activity_score_is_zero_for_identical_reports(self):
        self.assertEqual(
            usb_motion_probe.activity_score([1, 2, 3], [1, 2, 3]),
            0,
        )

    def test_activity_score_sums_changed_byte_distance(self):
        self.assertEqual(
            usb_motion_probe.activity_score([1, 2, 3], [1, 5, 0]),
            6,
        )

    def test_changed_byte_summary_reports_changed_positions(self):
        summary = usb_motion_probe.changed_byte_summary([1, 2, 3], [1, 5, 0])

        self.assertEqual(summary, "1:02->05 2:03->00")

    def test_movement_label_buckets_activity(self):
        self.assertEqual(usb_motion_probe.movement_label(0), "still")
        self.assertEqual(usb_motion_probe.movement_label(25), "small")
        self.assertEqual(usb_motion_probe.movement_label(250), "large")


if __name__ == "__main__":
    unittest.main()
