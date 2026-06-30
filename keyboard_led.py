import hid
import sys
import select
import tty
import termios
import time

def main():
    print("Opening PSMove...")
    devices = hid.enumerate(0x054c, 0x03d5)
    if not devices:
        print("No PSMove controller found.")
        return
    
    # Deduplicate by path so we only open the device once
    unique_paths = set()
    opened_devices = []
    for d in devices:
        path = d['path']
        if path not in unique_paths:
            unique_paths.add(path)
            dev = hid.device()
            try:
                dev.open_path(path)
                opened_devices.append(dev)
                print(f"Opened controller at path: {path}")
            except Exception as e:
                print(f"Could not open device at {path}: {e}")
            
    if not opened_devices:
        print("Failed to open any PSMove devices.")
        return

    print("PSMove device(s) opened successfully.")
    print("Instructions:")
    print("  Hold 'B' -> Blue")
    print("  Hold 'G' -> Green")
    print("  Hold 'R' -> Red")
    print("  Hold 'Y' -> Yellow")
    print("  Press 'Q' or Esc -> Quit")
    
    # Save terminal settings to restore later
    old_settings = termios.tcgetattr(sys.stdin)
    
    current_color = (0, 0, 0)
    last_key_time = 0
    last_char = None
    is_repeating = False
    
    try:
        tty.setcbreak(sys.stdin.fileno())
        
        while True:
            # Check if keyboard input is available (timeout 0.02 seconds)
            rlist, _, _ = select.select([sys.stdin], [], [], 0.02)
            
            if rlist:
                char = sys.stdin.read(1)
                
                # Check for quit
                if char.lower() == 'q' or ord(char) == 27: # Esc is ascii 27
                    print("\nQuitting...")
                    break
                
                now = time.time()
                
                # Identify if this is a repeat keypress or a new keypress
                if char == last_char:
                    # If it's the same key and arrived within 600ms, it's either the 
                    # first OS key-repeat (usually 250-500ms) or subsequent repeats (~30-100ms)
                    if now - last_key_time < 0.6:
                        is_repeating = True
                else:
                    # Different key is pressed
                    is_repeating = False
                
                if char.lower() == 'b':
                    current_color = (0, 0, 255) # Blue
                elif char.lower() == 'g':
                    current_color = (0, 255, 0) # Green
                elif char.lower() == 'r':
                    current_color = (255, 0, 0) # Red
                elif char.lower() == 'y':
                    current_color = (255, 255, 0) # Yellow
                    
                last_char = char
                last_key_time = now
            
            # Check if key was released.
            # If we are repeating, we expect keys every ~100ms, so we use a tight 150ms timeout.
            # If we just started pressing, we use a 550ms timeout to cover the initial key-repeat delay.
            timeout_val = 0.15 if is_repeating else 0.55
            
            if time.time() - last_key_time > timeout_val:
                current_color = (0, 0, 0)
                is_repeating = False
                last_char = None
                
            # Send the HID report (Layout 1) to all opened devices
            r, g, b = current_color
            
            # Layout 1 format: [0x02, rumble, R, G, B, 0x00]
            report = [0x02, 0x00, r, g, b, 0x00]
            report += [0x00] * (49 - len(report)) # Pad to 49 bytes
            
            for dev in opened_devices:
                try:
                    dev.write(report)
                except Exception:
                    pass
                    
            # Sleep for 10ms (100Hz update rate) to keep it smooth and responsive
            time.sleep(0.01)
            
    except Exception as e:
        print(f"\nError: {e}")
    finally:
        # Turn off LED on all devices
        off_report = [0x02, 0x00, 0x00, 0x00, 0x00, 0x00]
        off_report += [0x00] * (49 - len(off_report))
        for dev in opened_devices:
            try:
                dev.write(off_report)
                dev.close()
            except Exception:
                pass
        # Restore terminal settings
        termios.tcsetattr(sys.stdin, termios.TCSADRAIN, old_settings)
        print("Terminal settings restored. Goodbye!")

if __name__ == '__main__':
    main()
