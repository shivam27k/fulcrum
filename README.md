# Fulcrum

Offline Android workout planner and logger. No account, no ads, no internet permission.

## Install

Download an APK from the [latest release](https://github.com/shivam27k/fulcrum/releases/latest):

- `Fulcrum-arm64.apk` for almost every current phone.
- `Fulcrum-arm32.apk` for older 32-bit phones.

Needs Android 7 or newer. Open the file on your phone and allow installs from your browser when Android asks.

Your data stays on the phone. Use **Save backup** in the You tab before changing phones.

## Develop

    flutter test
    flutter build apk --release --split-per-abi

Design notes: `docs/DESIGN.md`. Exercise text is generated: `python tool/gen_exercises.py`.
