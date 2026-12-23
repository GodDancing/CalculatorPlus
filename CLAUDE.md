# CLAUDE.md

This file provides guidance to AI coding assistants working with the `CalculatorPlus` repository.

## Project Overview

**CalculatorPlus** (`com.goddancing.calculatorplus`) is an iOS jailbreak tweak (Logos / Objective-C / Objective-C++ / Swift) targeting `com.apple.calculator` and `Preferences`. It integrates:
- **Calculator History**: Persistent calculation history with tap-to-fill, swipe/long-press copy, single/bulk delete, and configurable auto-cleanup.
- **Unit & Currency Converter**: Powered by Apple's private `Calculate.framework`, supporting bidirectional conversion, bilingual (Chinese/English) search, per-category favorites pinning, and multi-source async currency rate fetching.
- **Preference Bundle (`CalculatorPlusPrefs`)**: Independent Settings entry (`Settings -> CalculatorPlus`) with feature toggles, auto-cleanup retention days, currency rate source selector (including custom API URL), and live language switching.

## Build & Package Commands

Requires [Theos](https://theos.dev/) (`$THEOS`), `ldid`, and an iOS SDK matching `TARGET := iphone:clang:16.5:14.0` (arm64 / arm64e).

```bash
# Bootstrap / environment check
./setup.sh --check

# Build for roothide (default)
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide

# Build for rootless
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

# Optional: specify custom Preferences.framework directory if your SDK lacks private frameworks
make clean package FINALPACKAGE=1 PREFERENCES_FRAMEWORK_DIR=/path/to/PrivateFrameworks
```

Output `.deb` packages are generated in `packages/` and signed with `ldid -S`.

## Architecture & Key Files

### Root Configuration
- `Makefile`: Main Theos tweak + subproject (`CalculatorPlusPrefs`) build definition. Links `UIKit`, `Foundation`, `AudioToolbox`, private `Calculate.framework`, and `-lroothide` when `THEOS_PACKAGE_SCHEME=roothide`.
- `control`: Debian package metadata (`Depends: mobilesubstrate, preferenceloader`, `Conflicts: com.fiore.calculatorhistory, com.fiore.calculatorconverter`).
- `CalculatorPlus.plist`: MobileSubstrate filter targeting `com.apple.calculator`.
- `layout/DEBIAN/postinst`: Restarts `Preferences` and `Calculator` after installation so settings appear immediately.
- `layout/Library/Tweak Support/CalculatorPlus.bundle/`: Localization bundles (`en.lproj`, `zh-Hans.lproj`) and `LocalizableUnits.strings`.

### Core (`src/Core/`)
- `Tweak.x`: Main Logos hooks into `Calculator`'s `DisplayView` / `CalculatorController`, unifying the history (left) and converter (right) navigation bar items, lazy-loading converter views, and preventing gesture delay (~350ms double-tap wait).
- `CPPaths.h` / `CPPaths.m`: Unified path resolution for `roothide` (`jbroot(...)`) and `rootless` (`ROOT_PATH_NS(...)`), plus legacy data migration from `CHEquations` / `CHDates`.
- `CPSettings.h` / `CPSettings.m`: Thread-safe preferences reader/writer (`com.goddancing.calculatorplus.plist`) with Darwin notification support.
- `CPLocalize.h` / `CPLocalize.m`: Runtime language switching (System / `zh-Hans` / `en`) across history UI, 16 unit categories, and 346 unit names/abbreviations.
- `DisplayValueBridge.swift` / `DisplayValueBridge.mm`: Bridges Swift `DisplayValue` internals in iOS Calculator.
- `CalculatorNumberFormatter.mm`: Number formatting wrapper.

### History (`src/History/`)
- `CalculatorHistoryRecordManager.h/.m`: Persistence, sorting, migration, and retention-based auto-cleanup.
- `CalculatorHistoryViewController.h/.mm`: History table UI, swipe actions, and tap-to-fill callback.
- `CalculatorHistoryExpressionFormatter.h/.m`: Safe expression/result formatting with bounds checks to prevent `NSRangeException`.

### Converter (`src/Converter/`)
- `CPCurrencyRateManager.h/.m`: Async currency rate fetcher with local caching and fallback across `exchangerate.fun`, `open.er-api.com`, `Frankfurter (ECB)`, Apple's native `CurrencyCache`, and custom JSON API URLs.
- `CCUnitDataProvider.h/.m`: Background-warmed unit/currency data provider backed by `CalculateUnits/` (`CalculateUnit`, `CalculateUnitCategory`, `CalculateUnitCollection`).
- `CCUnitDisplayView.mm`, `CCConversionDisplayView.mm`: Reusable converter display views with adaptive decimal precision (2–6 digits).
- `CCUnitSelectionViewController.m`, `CCUISearchResultViewController.m`, `CCUICurrencyFooterView.m`: Unit picker, bilingual search, favorites pinning, and rate source footer.

### Preferences (`CalculatorPlusPrefs/`)
- `CPPrefsRootListController.h/.m` & `entry.plist`: PreferenceBundle for iOS Settings.

## roothide / rootless Notes

- **Never hardcode `/var/mobile/...` or `/Library/...` paths in runtime code.** Always route file/bundle/preference paths through `CPPaths`.
- `THEOS_PACKAGE_SCHEME` defaults to `roothide` in `Makefile`. When building `roothide`, `-lroothide` is automatically linked.
- `rootful` is intentionally unsupported.

## License Boundary

See `LICENSE` and `NOTICE`. The MIT License applies **only** to original code, configuration, and modifications by GodDancing. Upstream code derived from `donato-fiore/CalculatorHistory` and `donato-fiore/CalculatorConverter` retains its original author's rights.
