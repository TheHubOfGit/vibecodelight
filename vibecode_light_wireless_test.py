import hid
import subprocess
import sys
import time

PSMOVE_VENDOR_ID = 0x054C
PSMOVE_PRODUCT_ID = 0x03D5
PSMOVE_REPORT_LENGTH = 49

TEST_COLORS = [
    ("RED", (255, 0, 0)),
    ("GREEN", (0, 255, 0)),
    ("YELLOW", (255, 255, 0)),
]


def build_status_report(color, rumble=0):
    r, g, b = color
    report = [0x02, 0x00, r, g, b, 0x00, rumble]
    report += [0x00] * (PSMOVE_REPORT_LENGTH - len(report))
    return report


def bus_type_name(bus_type):
    names = {
        0: "Unknown",
        1: "USB",
        2: "Bluetooth",
        3: "I2C",
        4: "SPI",
    }
    return names.get(bus_type, f"Unknown({bus_type})")


def unique_devices(devices):
    seen_paths = set()
    unique = []
    for device in devices:
        path = device.get("path")
        if path in seen_paths:
            continue
        seen_paths.add(path)
        unique.append(device)
    return unique


def is_motion_controller(device):
    product = (device.get("product_string") or "").lower()
    manufacturer = (device.get("manufacturer_string") or "").lower()
    return (
        device.get("vendor_id") == PSMOVE_VENDOR_ID
        and device.get("product_id") == PSMOVE_PRODUCT_ID
    ) or ("motion controller" in product and "sony" in manufacturer)


def enumerate_motion_devices():
    exact_matches = hid.enumerate(PSMOVE_VENDOR_ID, PSMOVE_PRODUCT_ID)
    if exact_matches:
        return unique_devices(exact_matches)

    return unique_devices(
        device for device in hid.enumerate() if is_motion_controller(device)
    )


def wait_for_motion_devices(
    timeout_seconds=20.0,
    interval_seconds=0.5,
    enumerate_func=enumerate_motion_devices,
    sleep_func=time.sleep,
    time_func=time.time,
):
    deadline = time_func() + timeout_seconds
    while True:
        devices = enumerate_func()
        if devices:
            return devices
        if time_func() >= deadline:
            return []
        sleep_func(interval_seconds)


def select_probe_devices(devices):
    motion_devices = [device for device in unique_devices(devices) if is_motion_controller(device)]
    bluetooth_devices = [
        device for device in motion_devices if device.get("bus_type") == 2
    ]
    return bluetooth_devices or motion_devices


def run_blueutil(args):
    try:
        completed = subprocess.run(
            ["blueutil"] + args,
            check=False,
            capture_output=True,
            text=True,
            timeout=15,
        )
    except FileNotFoundError:
        print("blueutil is not installed; skipping Bluetooth connection helper.", flush=True)
        return None
    except subprocess.TimeoutExpired:
        print(f"blueutil {' '.join(args)} timed out.", flush=True)
        return None

    output = (completed.stdout or completed.stderr).strip()
    if output:
        print(f"blueutil {' '.join(args)} -> {output}", flush=True)
    return completed.returncode


def connect_bluetooth_device(address):
    print(f"Requesting Bluetooth connection to {address}.", flush=True)
    run_blueutil(["--connect", address])
    run_blueutil(["--is-connected", address])


def open_devices(devices):
    opened = []
    for device_info in devices:
        path = device_info["path"]
        dev = hid.device()
        try:
            dev.open_path(path)
            opened.append((dev, device_info))
            print(f"Opened: {path!r}", flush=True)
        except Exception as exc:
            print(f"Could not open {path!r}: {exc}", flush=True)
    return opened


def write_report(opened_devices, report):
    writes = 0
    for dev, _ in opened_devices:
        dev.write(report)
        writes += 1
    return writes


def write_for(opened_devices, report, seconds):
    deadline = time.time() + seconds
    writes = 0
    while time.time() < deadline:
        writes += write_report(opened_devices, report)
        time.sleep(0.01)
    return writes


def print_device_table(devices):
    if not devices:
        print("No PSMove/Motion Controller HID devices found.", flush=True)
        return

    print("Detected PSMove/Motion Controller HID devices:", flush=True)
    for index, device in enumerate(devices, start=1):
        print(
            "  "
            f"{index}. bus={bus_type_name(device.get('bus_type'))} "
            f"usage_page={device.get('usage_page')} "
            f"usage={device.get('usage')} "
            f"product={device.get('product_string')!r} "
            f"path={device.get('path')!r}",
            flush=True,
        )


def run_probe(address=None):
    print("--- VibeCode Light Wireless PSMove Probe ---", flush=True)
    print("Pair the controller over Bluetooth, unplug USB, then run this script.", flush=True)
    print("It will prefer Bluetooth devices when macOS/hidapi reports one.", flush=True)
    print("", flush=True)

    if address:
        connect_bluetooth_device(address)
        print("Waiting up to 20s for macOS to expose a PSMove HID device...", flush=True)
        devices = wait_for_motion_devices()
    else:
        devices = enumerate_motion_devices()

    print_device_table(devices)

    selected_devices = select_probe_devices(devices)
    if not selected_devices:
        if address:
            print(
                "Bluetooth may be connected, but no Motion Controller HID device was exposed to hidapi.",
                flush=True,
            )
            print(
                "That means the wireless link has not become a usable HID controller for this script yet.",
                flush=True,
            )
        return 1

    if any(device.get("bus_type") == 2 for device in selected_devices):
        print("Testing Bluetooth device(s).", flush=True)
    else:
        print("No Bluetooth bus detected; testing available device(s) anyway.", flush=True)

    opened_devices = open_devices(selected_devices)
    if not opened_devices:
        print("No selected devices could be opened.", flush=True)
        return 1

    try:
        print("Turning LED off.", flush=True)
        write_for(opened_devices, build_status_report((0, 0, 0), 0), 0.3)

        for name, color in TEST_COLORS:
            print(f"Testing {name} LED for 0.75s.", flush=True)
            writes = write_for(opened_devices, build_status_report(color, 0), 0.75)
            print(f"  wrote {writes} color reports", flush=True)

        print("Testing motor-only vibration for 0.5s with LED off.", flush=True)
        writes = write_for(opened_devices, build_status_report((0, 0, 0), 0xFF), 0.5)
        print(f"  wrote {writes} vibration reports", flush=True)

        print("Testing normal transition pulse: green LED plus 0.1s vibration.", flush=True)
        writes = write_for(opened_devices, build_status_report((0, 255, 0), 0xFF), 0.1)
        writes += write_for(opened_devices, build_status_report((0, 255, 0), 0), 0.65)
        print(f"  wrote {writes} transition reports", flush=True)

        print("Probe complete. If you saw colors and felt vibration while unplugged, wireless output works.", flush=True)
        return 0
    finally:
        off = build_status_report((0, 0, 0), 0)
        for dev, _ in opened_devices:
            try:
                dev.write(off)
                dev.close()
            except Exception:
                pass


if __name__ == "__main__":
    bluetooth_address = sys.argv[1] if len(sys.argv) > 1 else None
    raise SystemExit(run_probe(bluetooth_address))
