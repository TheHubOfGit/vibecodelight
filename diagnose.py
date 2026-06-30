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
    
    # Deduplicate by path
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
                print(f"Opened: {path}")
            except Exception as e:
                print(f"Could not open {path}: {e}")
                
    if not opened_devices:
        print("No devices opened.")
        return
        
    print("\n--- PSMove Diagnostic Tool ---")
    print("This tool will help identify the correct Report ID and RGB byte offsets.")
    print("Instructions:")
    print("  1 - Select Report ID 0x02 (Standard: [0x02, rumble, R, G, B, ...])")
    print("  2 - Select Report ID 0x06 (Standard: [0x06, rumble1, rumble2, R, G, B, ...])")
    print("  3 - Select Report ID 0x02 (Alt: [0x02, 0,0,0,0,0,0, R, G, B, ...])")
    print("  4 - Select Report ID 0x06 (Alt: [0x06, R, G, B, ...])")
    print("")
    print("  R - Send pure RED (255, 0, 0)")
    print("  G - Send pure GREEN (0, 255, 0)")
    print("  B - Send pure BLUE (0, 0, 255)")
    print("  Y - Send pure YELLOW (255, 255, 0)")
    print("  O - Turn off LEDs")
    print("")
    print("  Q or Esc - Quit")
    
    old_settings = termios.tcgetattr(sys.stdin)
    
    selected_layout = 1
    current_color = (0, 0, 0)
    
    try:
        tty.setcbreak(sys.stdin.fileno())
        
        while True:
            # Check keyboard input
            rlist, _, _ = select.select([sys.stdin], [], [], 0.05)
            
            if rlist:
                char = sys.stdin.read(1)
                
                if char.lower() == 'q' or ord(char) == 27:
                    print("\nQuitting...")
                    break
                    
                # Select layouts
                if char in ('1', '2', '3', '4'):
                    selected_layout = int(char)
                    print(f"\nSwitched to Layout {selected_layout}")
                    
                # Select colors
                if char.lower() == 'r':
                    current_color = (255, 0, 0)
                    print("\nSelected Color: RED")
                elif char.lower() == 'g':
                    current_color = (0, 255, 0)
                    print("\nSelected Color: GREEN")
                elif char.lower() == 'b':
                    current_color = (0, 0, 255)
                    print("\nSelected Color: BLUE")
                elif char.lower() == 'y':
                    current_color = (255, 255, 0)
                    print("\nSelected Color: YELLOW")
                elif char.lower() == 'o':
                    current_color = (0, 0, 0)
                    print("\nSelected Color: OFF")
            
            # Construct report based on selected layout
            r, g, b = current_color
            
            if selected_layout == 1:
                # [0x02, rumble, R, G, B, ...]
                report = [0x02, 0x00, r, g, b, 0x00]
            elif selected_layout == 2:
                # [0x06, rumble1, rumble2, R, G, B, ...]
                report = [0x06, 0x00, 0x00, r, g, b, 0x00]
            elif selected_layout == 3:
                # [0x02, 6 bytes padding, R, G, B, ...]
                report = [0x02] + [0x00]*6 + [r, g, b]
            elif selected_layout == 4:
                # [0x06, R, G, B, ...]
                report = [0x06, r, g, b, 0x00]
                
            report += [0x00] * (49 - len(report)) # Pad to 49 bytes
            
            # Write to all opened devices
            for dev in opened_devices:
                try:
                    dev.write(report)
                except Exception as e:
                    pass
            
            # Print current status periodically (every 0.5s)
            # print(f"\rSending Layout {selected_layout} with color {current_color}...", end="")
            time.sleep(0.05)
            
    except Exception as e:
        print(f"\nError: {e}")
    finally:
        # Clean up
        for dev in opened_devices:
            try:
                dev.write([0x06] + [0x00]*48)
                dev.write([0x02] + [0x00]*48)
                dev.close()
            except:
                pass
        termios.tcsetattr(sys.stdin, termios.TCSADRAIN, old_settings)
        print("\nDiagnostic complete.")

if __name__ == '__main__':
    main()
