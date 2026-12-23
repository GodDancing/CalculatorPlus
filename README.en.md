# CalculatorPlus

[![Platform](https://img.shields.io/badge/iOS-14.0%E2%80%9317.x-blue.svg)](https://github.com/GodDancing/calculatorPlus)
[![Jailbreak](https://img.shields.io/badge/Jailbreak-roothide%20%7C%20rootless-orange.svg)](https://github.com/GodDancing/calculatorPlus)
[![License](https://img.shields.io/badge/License-MIT%20(see%20NOTICE)-green.svg)](./NOTICE)

[中文](README.md) | English

An enhanced iOS Calculator jailbreak tweak integrating calculation history and unit/currency conversion.

## Features

- **Calculation History**: Records expressions and results, supporting tap-to-refill, swipe/long-press to copy expression or result, and single-item or full deletion.
- **Unit & Currency Conversion**: Supports all built-in categories and currencies from `Calculate.framework`, with bidirectional swapping and search.
- **Favorite / Unfavorite**: Swipe left in the unit selection list to favorite or unfavorite units, pinned independently per category.
- **Dedicated Settings Panel** (Settings → CalculatorPlus):
  - Independent toggles for History and Unit Conversion
  - Auto-clear history toggle (off by default) and configurable retention days (default: 30 days)
  - Currency rate source selector (async fetch + local cache + fallback):
    1. `exchangerate.fun` (default, hourly updates)
    2. `open.er-api.com` (daily updates)
    3. `Frankfurter (ECB)` (European Central Bank, weekday updates)
    4. `Apple native CurrencyCache`
    5. `Custom API URL` (supports JSON containing `rates` or `conversion_rates`)
  - Manual language switcher at the bottom: Follow System / 简体中文 / English (hot-switches the history UI, 16 unit categories, and 346 unit names/abbreviations with bilingual search)
- **Legacy Data Migration**: Automatically imports `CHEquations` / `CHDates` and previous converter unit settings from Calculator's `standardUserDefaults` on first launch.

## Fixed Issues

- **Fixed missing Calculator launch animation (fade-in fallback)**: Removed synchronous `CCUnitDataProvider` initialization and main-thread blocking `[CurrencyCache refresh]` from `DisplayView didMoveToSuperview`, switching to lazy loading on button tap with fully async rate fetching.
- **Fixed Dopamine-roothide paths and crashes**: Unified `jbroot` / `ROOT_PATH_NS` path macros, merged resources into `CalculatorPlus.bundle`, and added null-pointer guards for `dlopen`, `dlsym`, `objc_getClass`, and `MSHookFunction`.
- **Fixed dual-tweak navigation bar conflicts**: Merged duplicate `DisplayView` hooks and `%property` declarations to cleanly manage the left history button and right converter button.
- **Fixed history formatting and interaction crashes**:
  - Added null checks for `expr` / `answer` and bounds checks for `=` and `>>` to prevent `NSRangeException` crashes.
  - Fixed regex replacement corruption on repeated numbers caused by matching against stale string offsets.
  - Fixed missing `completionHandler` calls on swipe-to-copy and out-of-bounds access in `CalculatorHistoryViewController`.
- **Fixed package config and filter**: Unified `CalculatorPlus.plist` to lowercase `com.apple.calculator`, corrected `INSTALL_TARGET_PROCESSES` to `Calculator`, and fixed merged `bridgedInit` symbol conflicts and 64-bit `NSInteger` type encoding (`q`).
- **Improved button responsiveness and launch smoothness**: Pre-warms unit data, cached rates, and history on background threads; switched to native `UIBarButtonItem` and disabled `delaysTouchesBegan/Ended` on `DisplayView` gestures to eliminate the ~350ms double-tap wait; reuses the converter panel view.
- **Fixed preferences not appearing immediately after install**: Added `DEBIAN/postinst` to restart `Preferences` and `Calculator` upon installation so `CalculatorPlus` appears in Settings right away.
- **Improved currency precision and footer info**: Adaptive decimal places (2–6 digits) based on value magnitude so small amounts are not rounded to `0.00` or `0.01`; footer displays the active rate source and update timestamp.

## Supported Environments

- **Jailbreak**: `roothide` (default build), `rootless` (architectures and paths supported; `rootful` dropped)
- **iOS Version**: iOS 14.0 – 16.x (compatible with iOS 17)
- **Dependencies**: `mobilesubstrate`, `preferenceloader`

## Conflicts

This tweak conflicts with the following original tweaks (`Conflicts` is declared in `control`; please uninstall them manually first):

- `com.fiore.calculatorhistory` (CalculatorHistory)
- `com.fiore.calculatorconverter` (CalculatorConverter)

## Data Storage

- **roothide**:
  - Data & cache: `jbroot("/var/mobile/Library/Application Support/CalculatorPlus/")`
  - Preferences: `jbroot("/var/mobile/Library/Preferences/com.goddancing.calculatorplus.plist")`
- **rootless**: Corresponding `ROOT_PATH_NS` paths.

## Building

```bash
# Set THEOS path (if not already configured in your shell environment)
export THEOS=/path/to/theos

# roothide (default)
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide

# rootless
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

Output `.deb` packages are placed in `packages/` and signed with `ldid -S`.

## Acknowledgments & License Boundary

This project integrates and fixes issues from two public projects by Donato Fiore (`donato-fiore`):

- [CalculatorHistory](https://github.com/donato-fiore/CalculatorHistory)
- [CalculatorConverter](https://github.com/donato-fiore/CalculatorConverter)

**License Notice**: The root `LICENSE` (MIT) applies **ONLY to original contributions and modifications by GodDancing**. Code and assets inherited from the two unlicensed upstream repositories are NOT covered by this MIT license; see `NOTICE` for details.
