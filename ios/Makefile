TARGET := iphone:clang:latest:15.0
ARCHS := arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DarkSword
DarkSword_FILES = Tweak.xm DSGame.mm DSMemoryIOS.mm DSOverlayView.m DSMenuView.m \
                  $(wildcard ../core/src/*.cpp)
DarkSword_CFLAGS = -fobjc-arc -I../core/include -Wno-deprecated-declarations
DarkSword_CCFLAGS = -std=c++17
DarkSword_FRAMEWORKS = UIKit CoreGraphics QuartzCore
DarkSword_PRIVATE_FRAMEWORKS = SpringBoard
DarkSword_CODESIGN_FLAGS = -SDarkSword.entitlements

include $(THEOS_MAKE_PATH)/tweak.mk
