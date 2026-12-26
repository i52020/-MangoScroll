# control is the sole manually maintained package version.
MANGO_VERSION_PREPARED := $(shell python3 tools/sync_version.py --prepare)
ifeq ($(strip $(MANGO_VERSION_PREPARED)),)
$(error Mango version generation failed)
endif
ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:16.0
THEOS_PACKAGE_SCHEME ?= rootless
include $(THEOS)/makefiles/common.mk
TWEAK_NAME = MangoScroll
MangoScroll_FILES = Tweak.xm
MangoScroll_CFLAGS = -fobjc-arc
MangoScroll_FRAMEWORKS = UIKit QuartzCore AVFoundation PhotosUI UniformTypeIdentifiers ImageIO Vision
include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
