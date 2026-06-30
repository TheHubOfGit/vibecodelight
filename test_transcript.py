import os
import glob
import json
import time

def find_latest_transcript():
    pattern = '/Users/michaelbrancazio/.gemini/antigravity/brain/*/.system_generated/logs/transcript.jsonl'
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
            seek_offset = min(size, 1024)
            f.seek(-seek_offset, os.SEEK_END)
            buffer = f.read(seek_offset)
            lines = buffer.split(b'\n')
            for line in reversed(lines):
                if line.strip():
                    return line.decode('utf-8')
    except Exception as e:
        print(f"Seek error: {e}")
    return None

def main():
    path = find_latest_transcript()
    print(f"Path: {path}")
    if not path:
        return
    
    print("Reading updates for 3 seconds...")
    start = time.time()
    last_line = None
    while time.time() - start < 3.0:
        line = get_last_line(path)
        if line != last_line:
            last_line = line
            print(f"\n--- Update ---")
            print(line)
        time.sleep(0.1)

if __name__ == '__main__':
    main()
