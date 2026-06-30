# VibeCode Light

VibeCode Light is a native macOS menu bar app for driving a Sony PlayStation Move controller light from Codex and Antigravity session state.

## Features

- Menu-bar-only macOS app with no Dock icon.
- Shows agent state on a PSMove controller LED:
  - Thinking: red
  - Completed: green
  - Waiting: yellow
  - Cleared/idle: off
- Optional vibration for completion/waiting transitions.
- Customizable state colors.
- Configurable polling interval.
- Clear, reconnect, reset colors, and quit controls.

## Build

```bash
swift test
./scripts/build_app.sh
```

The app bundle is written to:

```text
dist/VibeCode Light.app
```

## Run

```bash
./script/build_and_run.sh
```

## Package

```bash
./scripts/build_app.sh
hdiutil create -volname "VibeCode Light" -srcfolder "dist/VibeCode Light.app" -ov -format UDZO "dist/VibeCode Light.dmg"
```

## Notes

- Requires macOS 14 or newer.
- The local build script ad-hoc signs the app.
- The original Python utilities remain in the repo as probes and reference scripts.
