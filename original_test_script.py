import hid
import sys
import select
import tty
import termios
import time
import os
import glob
import json
import subprocess

SWITCH_VIBRATION_SECONDS = 0.1
SWITCH_VIBRATION_STRENGTH = 0xFF
PSMOVE_REPORT_LENGTH = 49

# Applications that host the chat interfaces
TARGET_APPS = {
    "Google Chrome", "Safari", "Firefox", "Microsoft Edge", 
    "Cursor", "Visual Studio Code", "Electron", "Antigravity", 
    "Brave Browser", "Opera", "Codex"
}

def build_status_report(color, rumble=0):
    r, g, b = color
    report = [0x02, 0x00, r, g, b, 0x00, rumble]
    report += [0x00] * (PSMOVE_REPORT_LENGTH - len(report))
    return report

def make_status_reports(color, previous_color, now, rumble_until):
    if color != previous_color:
        rumble_until = now + SWITCH_VIBRATION_SECONDS
        previous_color = color

    rumble = SWITCH_VIBRATION_STRENGTH if now < rumble_until else 0x00
    return [build_status_report(color, rumble)], previous_color, rumble_until

def find_latest_transcript():
    # Scan under the Antigravity brain folder for transcript files, matching hidden directories explicitly
    pattern = '/Users/michaelbrancazio/.gemini/antigravity/brain/*/.system_generated/logs/transcript.jsonl'
    files = glob.glob(pattern)
    if not files:
        return None
    # Sort files by modification time to monitor the active conversation
    files.sort(key=os.path.getmtime, reverse=True)
    return files[0]

def find_latest_codex_rollout():
    # Scan under the Codex sessions folder for rollout files
    pattern = '/Users/michaelbrancazio/.codex/sessions/2026/*/*/rollout-*.jsonl'
    files = glob.glob(pattern)
    if not files:
        return None
    files.sort(key=os.path.getmtime, reverse=True)
    return files[0]

def get_last_line(filepath):
    try:
        with open(filepath, 'rb') as f:
            f.seek(0, os.SEEK_END)
            size = f.tell()
            if size == 0:
                return None
            
            # Read backwards up to 64KB to ensure we capture the entire last line
            seek_offset = min(size, 65536)
            f.seek(-seek_offset, os.SEEK_END)
            buffer = f.read(seek_offset)
            
            lines = buffer.split(b'\n')
            for line in reversed(lines):
                if line.strip():
                    return line.decode('utf-8')
    except Exception:
        # Fallback to standard line reading if seek fails
        try:
            with open(filepath, 'r') as f:
                lines = f.readlines()
                if lines:
                    return lines[-1]
        except Exception:
            pass
    return None

def get_pending_feedback_files(filepath, current_mode):
    pending = set()
    try:
        with open(filepath, 'r', encoding='utf-8') as f:
            lines = f.readlines()
            
        # Find the index of the latest user input (start of the current turn)
        latest_user_input_idx = -1
        for idx, line in enumerate(lines):
            if not line.strip():
                continue
            try:
                data = json.loads(line)
                if current_mode == "ANTIGRAVITY":
                    if data.get("type") == "USER_INPUT":
                        latest_user_input_idx = idx
                else:  # CODEX mode
                    payload = data.get("payload", {})
                    payload_type = payload.get("type") if isinstance(payload, dict) else None
                    if data.get("type") == "event_msg" and payload_type == "user_message":
                        latest_user_input_idx = idx
            except Exception:
                pass
                
        # Only scan entries written in the current active turn
        start_idx = max(0, latest_user_input_idx)
        for idx in range(start_idx, len(lines)):
            line = lines[idx]
            if not line.strip():
                continue
            try:
                data = json.loads(line)
                msg_type = data.get("type")
                
                # Track files written with RequestFeedback: True
                tool_calls = data.get("tool_calls", [])
                if tool_calls:
                    for tc in tool_calls:
                        if tc.get("name") in ("write_to_file", "replace_file_content", "multi_replace_file_content"):
                            args = tc.get("args", {})
                            if isinstance(args, str):
                                try:
                                    args = json.loads(args)
                                except Exception:
                                    pass
                            if isinstance(args, dict):
                                meta = args.get("ArtifactMetadata", {})
                                if isinstance(meta, str):
                                    try:
                                        meta = json.loads(meta)
                                    except Exception:
                                        pass
                                if isinstance(meta, dict) and meta.get("RequestFeedback") is True:
                                    target_file = args.get("TargetFile")
                                    if target_file:
                                        target_file = target_file.strip('"\'')
                                        pending.add(target_file)
                                        
                # Track file approvals
                if current_mode == "ANTIGRAVITY":
                    if msg_type == "USER_INPUT":
                        content = data.get("content", "")
                        if "The user has approved this document" in content:
                            parts = content.split("Comments on artifact URI: file://")
                            if len(parts) > 1:
                                approved_file = parts[1].split()[0]
                                approved_file = approved_file.replace("%20", " ") # Decode spaces
                                pending.discard(approved_file)
                else:  # CODEX mode
                    pass
            except Exception:
                pass
    except Exception:
        pass
    return pending

def check_waiting_status(filepath, current_mode, last_processed_step):
    """
    Scans the recent steps of the current turn in the log file.
    Returns True if the turn contains an active ask_question tool call.
    """
    try:
        with open(filepath, 'rb') as f:
            f.seek(0, os.SEEK_END)
            size = f.tell()
            if size == 0:
                return False
            
            # Read backwards up to 64KB
            seek_offset = min(size, 65536)
            f.seek(-seek_offset, os.SEEK_END)
            buffer = f.read(seek_offset)
            
            lines = buffer.split(b'\n')
            
            # Parse lines from bottom to top, looking for the start of the turn
            for line in reversed(lines):
                if not line.strip():
                    continue
                try:
                    data = json.loads(line.decode('utf-8'))
                    
                    if current_mode == "ANTIGRAVITY":
                        msg_type = data.get("type")
                        tool_calls = data.get("tool_calls", [])
                        if tool_calls:
                            for tc in tool_calls:
                                if tc.get("name") == "ask_question":
                                    return True
                        if msg_type == "USER_INPUT":
                            break
                            
                    else:  # CODEX mode
                        msg_type = data.get("type")
                        payload = data.get("payload", {})
                        payload_type = payload.get("type") if isinstance(payload, dict) else None
                        
                        if msg_type == "response_item" and payload_type == "function_call":
                            name = payload.get("name")
                            if name == "ask_question":
                                return True
                        if msg_type == "event_msg" and payload_type == "user_message":
                            break
                except Exception:
                    pass
    except Exception:
        pass
    return False

last_focus_error_time = 0

def get_frontmost_app():
    global last_focus_error_time
    try:
        # This command does not use "System Events" (avoiding security/permission prompts on macOS)
        cmd = ['osascript', '-e', 'tell application (path to frontmost application as text) to get name']
        output = subprocess.check_output(cmd, stderr=subprocess.DEVNULL)
        return output.decode('utf-8').strip()
    except Exception as e:
        now = time.time()
        if now - last_focus_error_time > 10.0:  # Rate limit warnings to every 10 seconds
            last_focus_error_time = now
            print(f"\n[Warning] Focus detection failed (check macOS permissions): {e}", flush=True)
        return None

def main():
    print("Opening PSMove...", flush=True)
    devices = hid.enumerate(0x054c, 0x03d5)
    if not devices:
        print("No PSMove controller found.", flush=True)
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
                print(f"Opened controller at path: {path}", flush=True)
            except Exception as e:
                print(f"Could not open device at {path}: {e}", flush=True)
            
    if not opened_devices:
        print("Failed to open any PSMove devices.", flush=True)
        return

    print("PSMove device(s) opened successfully.", flush=True)
    print("\n--- VibeCode Light Status Monitor ---", flush=True)
    print("Supports both Antigravity and Codex session monitoring automatically.", flush=True)
    print("This script will show the state of the active agent:", flush=True)
    print("  - RED: Agent is thinking / executing tools", flush=True)
    print("  - GREEN: Agent has completed its result / query", flush=True)
    print("  - YELLOW: Agent is waiting for your approval / feedback", flush=True)
    print("  - OFF: Idle / Cleared", flush=True)
    print("", flush=True)
    print("Auto-Clear:", flush=True)
    print("  The Green light will auto-clear when you switch focus back to the chat application", flush=True)
    print("  (or automatically after 3 seconds if you are already viewing it).", flush=True)
    print("  The Yellow light will stay active until you answer the prompt or approve the plan.", flush=True)
    print("", flush=True)
    print("Controls:", flush=True)
    print("  Press [Any Key] (e.g. Space, Enter) -> Clear the status manually", flush=True)
    print("  Press 'Q' or Esc -> Quit", flush=True)
    print("-" * 50, flush=True)
    
    # Save terminal settings to restore later
    old_settings = termios.tcgetattr(sys.stdin)
    
    current_color = (0, 0, 0)
    previous_color = current_color
    rumble_until = 0.0
    last_processed_step = None
    manually_cleared = False
    led_state = "IDLE"
    completed_time = 0
    last_app = None
    
    # Find initial active transcript/rollout
    latest_ag = find_latest_transcript()
    latest_cx = find_latest_codex_rollout()
    
    mtime_ag = os.path.getmtime(latest_ag) if latest_ag else 0
    mtime_cx = os.path.getmtime(latest_cx) if latest_cx else 0
    
    if mtime_ag > mtime_cx:
        current_mode = "ANTIGRAVITY"
        transcript_path = latest_ag
    else:
        current_mode = "CODEX"
        transcript_path = latest_cx
    
    if transcript_path:
        print(f"Monitoring {current_mode} session: {transcript_path}", flush=True)
    else:
        print("Waiting for session logs to be created...", flush=True)
        
    last_transcript_check = 0
    last_focus_check = 0
    
    try:
        tty.setcbreak(sys.stdin.fileno())
        
        while True:
            now = time.time()
            
            # Check keyboard input (timeout 0.02 seconds)
            rlist, _, _ = select.select([sys.stdin], [], [], 0.02)
            
            if rlist:
                char = sys.stdin.read(1)
                
                # Check for quit
                if char.lower() == 'q' or ord(char) == 27: # Esc is ascii 27
                    print("\nQuitting...", flush=True)
                    break
                
                # Any other key clears the status
                print("\nStatus cleared manually.", flush=True)
                manually_cleared = True
            
            # Periodically verify/find the active session path (every 3 seconds)
            if now - last_transcript_check > 3.0:
                last_transcript_check = now
                latest_ag = find_latest_transcript()
                latest_cx = find_latest_codex_rollout()
                
                mtime_ag = os.path.getmtime(latest_ag) if latest_ag else 0
                mtime_cx = os.path.getmtime(latest_cx) if latest_cx else 0
                
                active_type = None
                active_path = None
                
                if mtime_ag > mtime_cx:
                    active_type = "ANTIGRAVITY"
                    active_path = latest_ag
                elif mtime_cx > 0:
                    active_type = "CODEX"
                    active_path = latest_cx
                    
                if active_path and active_path != transcript_path:
                    transcript_path = active_path
                    current_mode = active_type
                    print(f"\nSwitched to active {current_mode} session: {transcript_path}", flush=True)
            
            # Read session log and determine state
            if transcript_path:
                last_line = get_last_line(transcript_path)
                if last_line:
                    try:
                        data = json.loads(last_line)
                        
                        if current_mode == "ANTIGRAVITY":
                            step_index = data.get("step_index")
                            source = data.get("source")
                            msg_type = data.get("type")
                            
                            # If a new step has occurred, reset the manual clear and parse new state
                            if step_index != last_processed_step:
                                last_processed_step = step_index
                                manually_cleared = False
                                
                                if source == "MODEL" and msg_type == "PLANNER_RESPONSE":
                                    tool_calls = data.get("tool_calls", [])
                                    if not tool_calls:
                                        # Turn finished. Check for pending approvals or ask_question
                                        pending_files = get_pending_feedback_files(transcript_path, current_mode)
                                        if pending_files or check_waiting_status(transcript_path, current_mode, last_processed_step):
                                            led_state = "WAITING"
                                        else:
                                            led_state = "COMPLETED"
                                        completed_time = now
                                        last_app = get_frontmost_app()
                                    else:
                                        # Turn still running, but could be blocked on ask_question
                                        has_ask_question = False
                                        for tc in tool_calls:
                                            if tc.get("name") == "ask_question":
                                                has_ask_question = True
                                                break
                                        if has_ask_question:
                                            led_state = "WAITING"
                                            completed_time = now
                                            last_app = get_frontmost_app()
                                        else:
                                            led_state = "THINKING"
                                else:
                                    led_state = "THINKING"
                                    
                                print(f"\n[Step {step_index}] {source} ({msg_type}) -> LED State: {led_state}", flush=True)
                                
                        else:  # CODEX mode
                            msg_type = data.get("type")
                            payload = data.get("payload", {})
                            payload_type = payload.get("type") if isinstance(payload, dict) else None
                            step_index = data.get("timestamp")
                            
                            if step_index != last_processed_step:
                                last_processed_step = step_index
                                manually_cleared = False
                                
                                if payload_type == "task_complete":
                                    # Turn finished. Check for pending approvals or ask_question
                                    pending_files = get_pending_feedback_files(transcript_path, current_mode)
                                    if pending_files or check_waiting_status(transcript_path, current_mode, last_processed_step):
                                        led_state = "WAITING"
                                    else:
                                        led_state = "COMPLETED"
                                    completed_time = now
                                    last_app = get_frontmost_app()
                                elif msg_type == "response_item" and payload_type == "function_call":
                                    # Check if calling ask_question
                                    name = payload.get("name")
                                    if name == "ask_question":
                                        led_state = "WAITING"
                                        completed_time = now
                                        last_app = get_frontmost_app()
                                    else:
                                        led_state = "THINKING"
                                else:
                                    led_state = "THINKING"
                                    
                                print(f"\n[Codex Event] {msg_type} ({payload_type}) -> LED State: {led_state}", flush=True)
                                
                    except Exception as e:
                        print(f"\n[Error parsing step] Line: {last_line[:100]}... | Error: {e}", flush=True)
            
            # Check macOS application focus periodically (every 0.5 seconds)
            if now - last_focus_check > 0.5:
                last_focus_check = now
                current_app = get_frontmost_app()
                
                # Debug print when active app changes
                if current_app and last_app and current_app != last_app:
                    print(f"[Focus Change] -> {current_app}", flush=True)
                
                # Auto-clearing ONLY applies to COMPLETED (Green) status.
                # WAITING (Yellow) status stays active until the user answers/approves.
                if led_state == "COMPLETED" and not manually_cleared:
                    if current_app in TARGET_APPS:
                        # If user just focused on the target app, or has been in it for 3+ seconds
                        if last_app and current_app != last_app:
                            manually_cleared = True
                            print(f"\nStatus cleared: User focused on {current_app}.", flush=True)
                        elif now - completed_time > 3.0:
                            manually_cleared = True
                            print(f"\nStatus cleared: Acknowledged in {current_app}.", flush=True)
                            
                last_app = current_app

            # Determine color based on states
            if manually_cleared:
                current_color = (0, 0, 0)
            else:
                if led_state == "THINKING":
                    current_color = (255, 0, 0) # Red
                elif led_state == "COMPLETED":
                    current_color = (0, 255, 0) # Green
                elif led_state == "WAITING":
                    current_color = (255, 255, 0) # Yellow (Red + Green)
                else:
                    current_color = (0, 0, 0)
                    
            reports, previous_color, rumble_until = make_status_reports(
                current_color,
                previous_color,
                now,
                rumble_until,
            )
            
            for dev in opened_devices:
                try:
                    for report in reports:
                        dev.write(report)
                except Exception:
                    pass
                    
            # Sleep to prevent high CPU usage
            time.sleep(0.01)
            
    except Exception as e:
        print(f"\nError: {e}", flush=True)
    finally:
        # Turn off LED on all devices
        off_reports = [
            build_status_report((0x00, 0x00, 0x00), 0x00),
        ]
        for dev in opened_devices:
            try:
                for report in off_reports:
                    dev.write(report)
                dev.close()
            except Exception:
                pass
        # Restore terminal settings
        termios.tcsetattr(sys.stdin, termios.TCSADRAIN, old_settings)
        print("Terminal settings restored. Goodbye!", flush=True)

if __name__ == '__main__':
    main()
