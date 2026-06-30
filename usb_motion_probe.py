import argparse
import ctypes
import os
import sys
import time

import hid

PSMOVE_VENDOR_ID = 0x054C
PSMOVE_PRODUCT_ID = 0x03D5
PSMOVEAPI_DIR = "/Users/michaelbrancazio/Documents/Projects/PSMove/psmoveapi"
PSMOVEAPI_BUILD_DIR = os.path.join(PSMOVEAPI_DIR, "build")

CONN_BLUETOOTH = 0
CONN_USB = 1
CONN_UNKNOWN = 2


class PSMove(ctypes.Structure):
    pass


def activity_score(previous, current):
    return sum(abs(int(a) - int(b)) for a, b in zip(previous, current))


def changed_byte_summary(previous, current, limit=12):
    changes = []
    for index, (old, new) in enumerate(zip(previous, current)):
        if old != new:
            changes.append(f"{index}:{old:02x}->{new:02x}")
        if len(changes) >= limit:
            break
    return " ".join(changes) if changes else "none"


def movement_label(score):
    if score == 0:
        return "still"
    if score < 100:
        return "small"
    return "large"


def load_psmoveapi():
    lib_path = os.path.join(PSMOVEAPI_BUILD_DIR, "libpsmoveapi.dylib")
    if not os.path.exists(lib_path):
        return None, f"libpsmoveapi.dylib not found at {lib_path}"

    try:
        lib = ctypes.CDLL(lib_path)
    except OSError as exc:
        return None, str(exc)

    move_ptr = ctypes.POINTER(PSMove)

    lib.psmove_count_connected.argtypes = []
    lib.psmove_count_connected.restype = ctypes.c_int

    lib.psmove_connect.argtypes = []
    lib.psmove_connect.restype = move_ptr

    lib.psmove_connection_type.argtypes = [move_ptr]
    lib.psmove_connection_type.restype = ctypes.c_int

    lib.psmove_poll.argtypes = [move_ptr]
    lib.psmove_poll.restype = ctypes.c_int

    lib.psmove_get_accelerometer.argtypes = [
        move_ptr,
        ctypes.POINTER(ctypes.c_int),
        ctypes.POINTER(ctypes.c_int),
        ctypes.POINTER(ctypes.c_int),
    ]
    lib.psmove_get_gyroscope.argtypes = [
        move_ptr,
        ctypes.POINTER(ctypes.c_int),
        ctypes.POINTER(ctypes.c_int),
        ctypes.POINTER(ctypes.c_int),
    ]
    lib.psmove_get_buttons.argtypes = [move_ptr]
    lib.psmove_get_buttons.restype = ctypes.c_uint

    lib.psmove_disconnect.argtypes = [move_ptr]

    if hasattr(lib, "psmove_enable_orientation"):
        lib.psmove_enable_orientation.argtypes = [move_ptr, ctypes.c_bool]
    if hasattr(lib, "psmove_has_orientation"):
        lib.psmove_has_orientation.argtypes = [move_ptr]
        lib.psmove_has_orientation.restype = ctypes.c_bool
    if hasattr(lib, "psmove_get_orientation"):
        lib.psmove_get_orientation.argtypes = [
            move_ptr,
            ctypes.POINTER(ctypes.c_float),
            ctypes.POINTER(ctypes.c_float),
            ctypes.POINTER(ctypes.c_float),
            ctypes.POINTER(ctypes.c_float),
        ]

    return lib, None


def connection_name(connection_type):
    if connection_type == CONN_USB:
        return "USB"
    if connection_type == CONN_BLUETOOTH:
        return "Bluetooth"
    return f"Unknown({connection_type})"


def psmoveapi_probe(seconds):
    lib, error = load_psmoveapi()
    if lib is None:
        print(f"psmoveapi unavailable: {error}", flush=True)
        return False

    count = lib.psmove_count_connected()
    print(f"psmoveapi connected controllers: {count}", flush=True)
    if count <= 0:
        return False

    move = lib.psmove_connect()
    if not move:
        print("psmoveapi could not connect to the first controller.", flush=True)
        return False

    got_data = False
    try:
        conn_type = lib.psmove_connection_type(move)
        print(f"psmoveapi connection type: {connection_name(conn_type)}", flush=True)
        if conn_type == CONN_USB:
            print("psmoveapi docs state live sensor polling is disabled over USB.", flush=True)

        if hasattr(lib, "psmove_enable_orientation"):
            lib.psmove_enable_orientation(move, True)

        ax = ctypes.c_int()
        ay = ctypes.c_int()
        az = ctypes.c_int()
        gx = ctypes.c_int()
        gy = ctypes.c_int()
        gz = ctypes.c_int()
        qw = ctypes.c_float()
        qx = ctypes.c_float()
        qy = ctypes.c_float()
        qz = ctypes.c_float()

        deadline = time.time() + seconds
        last_print = 0.0
        while time.time() < deadline:
            seq = lib.psmove_poll(move)
            if seq:
                got_data = True
                lib.psmove_get_accelerometer(move, ctypes.byref(ax), ctypes.byref(ay), ctypes.byref(az))
                lib.psmove_get_gyroscope(move, ctypes.byref(gx), ctypes.byref(gy), ctypes.byref(gz))
                buttons = lib.psmove_get_buttons(move)
                orientation_text = "orientation unavailable"
                if hasattr(lib, "psmove_has_orientation") and lib.psmove_has_orientation(move):
                    lib.psmove_get_orientation(
                        move,
                        ctypes.byref(qw),
                        ctypes.byref(qx),
                        ctypes.byref(qy),
                        ctypes.byref(qz),
                    )
                    orientation_text = (
                        f"q=({qw.value:+.3f},{qx.value:+.3f},"
                        f"{qy.value:+.3f},{qz.value:+.3f})"
                    )
                if time.time() - last_print > 0.05:
                    print(
                        "\r"
                        f"seq={seq:3d} "
                        f"acc=({ax.value:6d},{ay.value:6d},{az.value:6d}) "
                        f"gyro=({gx.value:6d},{gy.value:6d},{gz.value:6d}) "
                        f"buttons=0x{buttons:06x} {orientation_text}",
                        end="",
                        flush=True,
                    )
                    last_print = time.time()
            time.sleep(0.002)
        if got_data:
            print("", flush=True)
    finally:
        lib.psmove_disconnect(move)

    if not got_data:
        print("psmoveapi produced no live sensor samples during this run.", flush=True)
    return got_data


def enumerate_usb_motion_devices():
    devices = []
    seen = set()
    for device in hid.enumerate(PSMOVE_VENDOR_ID, PSMOVE_PRODUCT_ID):
        path = device.get("path")
        if path in seen:
            continue
        seen.add(path)
        devices.append(device)
    return devices


def raw_hid_probe(seconds):
    devices = enumerate_usb_motion_devices()
    print(f"hidapi PSMove USB paths: {len(devices)}", flush=True)
    for index, device in enumerate(devices, start=1):
        print(
            f"  {index}. bus_type={device.get('bus_type')} "
            f"usage_page={device.get('usage_page')} usage={device.get('usage')} "
            f"path={device.get('path')!r}",
            flush=True,
        )

    if not devices:
        return False

    got_report = False
    for device_info in devices:
        dev = hid.device()
        path = device_info["path"]
        try:
            dev.open_path(path)
            dev.set_nonblocking(True)
        except Exception as exc:
            print(f"Could not open {path!r}: {exc}", flush=True)
            continue

        print(f"Reading raw HID input from {path!r} for {seconds:.1f}s.", flush=True)
        previous = None
        deadline = time.time() + seconds
        while time.time() < deadline:
            report = dev.read(64, timeout_ms=50)
            if report:
                got_report = True
                if previous is None:
                    print(f"first report len={len(report)} bytes={report[:32]}", flush=True)
                else:
                    score = activity_score(previous, report)
                    print(
                        "\r"
                        f"raw activity={score:5d} {movement_label(score):>5} "
                        f"changes={changed_byte_summary(previous, report)}",
                        end="",
                        flush=True,
                    )
                previous = report
            time.sleep(0.002)
        dev.close()
        if previous is not None:
            print("", flush=True)

    if not got_report:
        print("hidapi produced no raw input reports while USB was plugged in.", flush=True)
    return got_report


def main():
    parser = argparse.ArgumentParser(
        description="Probe live PSMove movement/orientation data while plugged in over USB."
    )
    parser.add_argument("--seconds", type=float, default=8.0, help="seconds to sample each probe")
    args = parser.parse_args()

    print("--- PSMove USB Live Motion Probe ---", flush=True)
    print("This tests whether live motion/orientation is available while USB is plugged in.", flush=True)
    print("", flush=True)

    api_ok = psmoveapi_probe(args.seconds)
    print("", flush=True)
    raw_ok = raw_hid_probe(args.seconds)

    if not api_ok and not raw_ok:
        print("", flush=True)
        print("Result: no live movement/orientation stream was exposed over USB.", flush=True)
        print("The controller can still accept USB output reports for LED/rumble.", flush=True)
        print("For live sensors, this PSMove stack expects Bluetooth polling.", flush=True)
        return 1

    print("", flush=True)
    print("Result: live input was observed. Move the controller while the values change above.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
