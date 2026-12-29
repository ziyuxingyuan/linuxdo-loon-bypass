TARGET = iphone:clang:latest:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LinuxDoBypass
LinuxDoBypass_FILES = Tweak.m fishhook.c
LinuxDoBypass_FRAMEWORKS = Foundation
LinuxDoBypass_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/tweak.mk
