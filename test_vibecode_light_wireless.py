import sys
import types
import unittest

sys.modules.setdefault("hid", types.SimpleNamespace())

import vibecode_light_wireless_test as wireless


class VibeCodeLightWirelessTest(unittest.TestCase):
    def test_wireless_probe_uses_same_status_report_layout(self):
        report = wireless.build_status_report((0, 255, 0), 0xFF)

        self.assertEqual(report[0], 0x02)
        self.assertEqual(report[1:5], [0x00, 0, 255, 0])
        self.assertEqual(report[5:7], [0x00, 0xFF])
        self.assertEqual(len(report), 49)

    def test_bus_type_names_identify_bluetooth(self):
        self.assertEqual(wireless.bus_type_name(1), "USB")
        self.assertEqual(wireless.bus_type_name(2), "Bluetooth")
        self.assertEqual(wireless.bus_type_name(99), "Unknown(99)")

    def test_selects_bluetooth_devices_when_available(self):
        devices = [
            {"path": b"usb", "vendor_id": 0x054C, "product_id": 0x03D5, "bus_type": 1},
            {"path": b"bt", "vendor_id": 0x054C, "product_id": 0x03D5, "bus_type": 2},
        ]

        selected = wireless.select_probe_devices(devices)

        self.assertEqual([device["path"] for device in selected], [b"bt"])

    def test_wait_for_motion_devices_returns_when_device_appears(self):
        calls = []

        def enumerate_func():
            calls.append(True)
            if len(calls) == 1:
                return []
            return [{"path": b"bt", "vendor_id": 0x054C, "product_id": 0x03D5, "bus_type": 2}]

        devices = wireless.wait_for_motion_devices(
            timeout_seconds=1.0,
            interval_seconds=0.0,
            enumerate_func=enumerate_func,
            sleep_func=lambda _: None,
            time_func=lambda: len(calls) * 0.1,
        )

        self.assertEqual([device["path"] for device in devices], [b"bt"])


if __name__ == "__main__":
    unittest.main()
