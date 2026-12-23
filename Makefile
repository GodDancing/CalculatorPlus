THEOS ?= $(HOME)/theos
export THEOS
ifdef PREFERENCES_FRAMEWORK_DIR
export PREFERENCES_FRAMEWORK_DIR
endif

TARGET := iphone:clang:16.5:14.0
ARCHS := arm64 arm64e
INSTALL_TARGET_PROCESSES = Calculator Preferences
THEOS_PACKAGE_SCHEME ?= roothide
export THEOS_PACKAGE_SCHEME

TARGET_CODESIGN = ldid
TARGET_CODESIGN_FLAGS = -S

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CalculatorPlus

CalculatorPlus_FILES = \
	src/Core/Tweak.x \
	src/Core/CPPaths.m \
	src/Core/CPSettings.m \
	src/Core/CPLocalize.m \
	src/Core/DisplayValueBridge.mm \
	src/Core/DisplayValueBridge.swift \
	src/Core/CalculatorNumberFormatter.mm \
	src/Core/NSBundle+CalculatorUnit.m \
	src/Core/NSObject+SwiftIvar.m \
	src/Core/UIImage+CalculatorPlus.m \
	src/Core/UIFont+Rounded.m \
	src/Core/UILabel+EffectiveTextBounds.m \
	src/History/CalculatorHistoryRecord.m \
	src/History/CalculatorHistoryRecordManager.m \
	src/History/CalculatorHistoryRecordCell.m \
	src/History/CalculatorHistoryExpressionFormatter.m \
	src/History/CalculatorHistoryViewController.mm \
	src/History/Utils.m \
	src/Converter/CalculateUnits/CalculateUnit.m \
	src/Converter/CalculateUnits/CalculateUnitCategory.m \
	src/Converter/CalculateUnits/CalculateUnitCollection.m \
	src/Converter/CPCurrencyRateManager.m \
	src/Converter/CCUnitDataProvider.m \
	src/Converter/CCUnitDisplayView.mm \
	src/Converter/CCConversionDisplayView.mm \
	src/Converter/CCUICurrencyFooterView.m \
	src/Converter/CCUISearchResultViewController.m \
	src/Converter/CCUnitSelectionViewController.m

CalculatorPlus_CFLAGS = -fobjc-arc -I$(THEOS_PROJECT_DIR)/include -I$(THEOS_PROJECT_DIR)/src/Core -I$(THEOS_PROJECT_DIR)/src/History -I$(THEOS_PROJECT_DIR)/src/Converter -I$(THEOS_PROJECT_DIR)/src/Converter/CalculateUnits
CalculatorPlus_CCFLAGS = -fobjc-arc
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
CalculatorPlus_LDFLAGS = -lroothide
endif
CalculatorPlus_FRAMEWORKS = UIKit Foundation AudioToolbox
CalculatorPlus_PRIVATE_FRAMEWORKS = Calculate
CalculatorPlus_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries

SUBPROJECTS += CalculatorPlusPrefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
