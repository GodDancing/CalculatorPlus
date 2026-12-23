TARGET := iphone:clang:16.5:14.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = CalculatorPlusPrefs

CalculatorPlusPrefs_FILES = CPPrefsRootListController.m
CalculatorPlusPrefs_FRAMEWORKS = UIKit Foundation
CalculatorPlusPrefs_PRIVATE_FRAMEWORKS = Preferences
CalculatorPlusPrefs_EXTRA_FRAMEWORKS =
CalculatorPlusPrefs_INSTALL_PATH = /Library/PreferenceBundles
CalculatorPlusPrefs_CFLAGS = -fobjc-arc
ifdef PREFERENCES_FRAMEWORK_DIR
CalculatorPlusPrefs_LDFLAGS = -F$(PREFERENCES_FRAMEWORK_DIR)
endif
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
CalculatorPlusPrefs_LDFLAGS += -lroothide
endif

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceLoader/Preferences/CalculatorPlusPrefs.plist$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/icon.png $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceLoader/Preferences/CalculatorPlusPrefs.png$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/icon@2x.png $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceLoader/Preferences/CalculatorPlusPrefs@2x.png$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/icon@3x.png $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceLoader/Preferences/CalculatorPlusPrefs@3x.png$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/icon.png $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceBundles/CalculatorPlusPrefs.bundle/CalculatorPlusPrefs.png$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/icon@2x.png $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceBundles/CalculatorPlusPrefs.bundle/CalculatorPlusPrefs@2x.png$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/icon@3x.png $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceBundles/CalculatorPlusPrefs.bundle/CalculatorPlusPrefs@3x.png$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceBundles/CalculatorPlusPrefs.bundle/entry.plist$(ECHO_END)
