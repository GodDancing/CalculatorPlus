# Contributing to CalculatorPlus

Thank you for your interest in contributing to **CalculatorPlus**!

## Prerequisites

- macOS or Linux with [Theos](https://theos.dev/docs/installation) installed (`$THEOS` configured)
- `ldid` and Xcode / Clang toolchain
- iOS 16.5 SDK (`iPhoneOS16.5.sdk`, or adjust `TARGET` in `Makefile` locally without committing unrelated SDK changes)
- Jailbroken iOS device (iOS 14.0–17.x, `roothide` or `rootless`) for testing

## Development Setup

```bash
git clone https://github.com/GodDancing/CalculatorPlus.git
cd calculatorPlus
./setup.sh --check
```

Build a `.deb` package:

```bash
# roothide (default)
./setup.sh --build --scheme roothide

# rootless
./setup.sh --build --scheme rootless
```

## Coding Guidelines

- **Path Safety**: Never hardcode `/var/mobile/...` or `/Library/...` paths in Objective-C/Logos code. Always use helpers in `src/Core/CPPaths.h` (`jbroot` / `ROOT_PATH_NS` abstraction).
- **ARC & Safety**: All Objective-C/Objective-C++ files compile with `-fobjc-arc`. Always guard `dlopen`, `dlsym`, `objc_getClass`, `MSHookFunction`, and string range operations against `nil` / out-of-bounds access.
- **Main Thread**: Keep `DisplayView` initialization and network requests (e.g., currency rate fetching) asynchronous and off the main thread.
- **Localization**: Update both `en.lproj` and `zh-Hans.lproj` under `layout/Library/Tweak Support/CalculatorPlus.bundle/` when adding user-facing strings.

## License & Upstream Attribution

Please review `LICENSE` and `NOTICE` before submitting a pull request:
- Original contributions to CalculatorPlus are licensed under the **MIT License** (`LICENSE`).
- Upstream code derived from `donato-fiore/CalculatorHistory` and `donato-fiore/CalculatorConverter` is **not** covered by MIT and retains its original author's rights (see `NOTICE`).
- Do not include proprietary Apple SDK binaries or private framework headers beyond what is already present in `include/`.

## Submitting Changes

1. Fork the repository and create a feature/fix branch from `main`.
2. Test on at least `roothide` or `rootless` (mention which scheme and iOS version you tested on).
3. Open a Pull Request with a clear description of the bug fix or feature.
