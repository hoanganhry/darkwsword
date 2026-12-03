TARGET := iphone:clang:latest:15.0
ARCHS := arm64
INSTALL_TARGET_PROCESSES = DarkSword
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = DarkSword

DarkSword_FILES = main.m \
                  DSAppDelegate.m \
                  DSControlViewController.m \
                  ../ios/DSGame.mm \
                  ../ios/DSMemoryIOS.mm \
                  ../ios/DSOverlayView.m \
                  $(wildcard ../core/src/*.cpp)

DarkSword_CFLAGS = -fobjc-arc -I../core/include -I../ios \
                   -Wno-deprecated-declarations -Wno-unused-parameter
DarkSword_CCFLAGS = -std=c++17
DarkSword_FRAMEWORKS = UIKit CoreGraphics QuartzCore
DarkSword_CODESIGN_FLAGS = -SDarkSword.entitlements

include $(THEOS_MAKE_PATH)/application.mk

after-install::
	install.exec "killall -9 DarkSword || true"
