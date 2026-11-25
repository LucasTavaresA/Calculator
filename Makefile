.DEFAULT_GOAL := help
CONTAINER ?= docker
BUILD_DIR ?= ./build/
LINUX_OUT := $(BUILD_DIR)linux/
WINDOWS_OUT := $(BUILD_DIR)windows/
ANDROID_OUT := $(BUILD_DIR)android/
DEBIAN_OUT := $(BUILD_DIR)debian/
NPROC ?= $$(nproc)

LINUX_RAYLIB := ./libs/native/linux-x64/libraylib.so
WINDOWS_RAYLIB := ./libs/native/win-x64/raylib.dll
MACOS_RAYLIB := ./libs/native/osx/libraylib.dylib
MACOS_ARCHS := x64 arm64
MACOS_VERSION := $(shell sed -n 's/.*APP_VERSION = "\(.*\)";/\1/p' Calculator/Calculator.cs)
ANDROID_ABIS := arm64-v8a armeabi-v7a x86 x86_64
ANDROID_RAYLIB := $(foreach abi,$(ANDROID_ABIS),CalculatorAndroid/Native/$(abi)/libraylib.so)

SOURCES := Directory.Build.props CalculatorAndroid/Resources/mipmap-xxxhdpi/appicon.png \
	$(shell find Calculator CalculatorDesktop raylib-cs/Raylib-cs \( -name bin -o -name obj \) -prune -o -type f -print)
ANDROID_SOURCES := $(shell find CalculatorAndroid \( -name bin -o -name obj -o -name Native \) -prune -o -type f -print)

help:
	@echo "Usage:"
	@echo "  make run"
	@echo ""
	@echo "  [debug|release]-[linux|macos|windows|android]"
	@echo "  raylib-[linux|windows-mingw|android]  Build raylib"
	@echo "  raylib-macos                          Download the raylib release"
	@echo "  release-debian                        Linux release built in a debian container"
	@echo "  run"
	@echo "  run-android                           Install and run APK on connected device"
	@echo "  clean                                 Remove build files"

run: $(LINUX_OUT)CalculatorDesktop
	$(LINUX_OUT)CalculatorDesktop

run-wine: $(WINDOWS_OUT)CalculatorDesktop.exe
	wine $(WINDOWS_OUT)CalculatorDesktop.exe

CLEAN_OBJ := rm -rf Calculator/bin Calculator/obj CalculatorDesktop/bin CalculatorDesktop/obj \
	CalculatorAndroid/bin CalculatorAndroid/obj raylib-cs/Raylib-cs/bin raylib-cs/Raylib-cs/obj

clean:
	$(CLEAN_OBJ) $(BUILD_DIR)

# Linux
raylib-linux: $(LINUX_RAYLIB)

$(LINUX_RAYLIB):
	$(MAKE) -C raylib/src clean
	$(MAKE) -C raylib/src PLATFORM=PLATFORM_DESKTOP RAYLIB_LIBTYPE=SHARED -j$(NPROC)
	mkdir -p ./libs/native/linux-x64 || true
	cp ./raylib/src/libraylib.so.6.0.0 $(LINUX_RAYLIB)

debug-linux: $(LINUX_RAYLIB)
	dotnet build -o $(LINUX_OUT) -f net10.0 CalculatorDesktop /p:DEBUG="1"

release-linux: $(LINUX_OUT)CalculatorDesktop

$(LINUX_OUT)CalculatorDesktop: $(SOURCES) $(LINUX_RAYLIB)
	$(CLEAN_OBJ) $(LINUX_OUT)
	dotnet publish -o $(LINUX_OUT) -f net10.0 -c Release CalculatorDesktop

release-debian:
	rm -rf $(DEBIAN_OUT)
	$(CONTAINER) build -t calc-debian .
	$(CONTAINER) rm -f calc-debian-container
	$(CONTAINER) create --name calc-debian-container calc-debian
	mkdir -p $(DEBIAN_OUT) || true
	$(CONTAINER) cp calc-debian-container:/Calculator/build/linux/CalculatorDesktop $(DEBIAN_OUT)CalculatorDesktop
	$(CONTAINER) rm -f calc-debian-container
	$(CONTAINER) rmi -f calc-debian

# macos
raylib-macos: $(MACOS_RAYLIB)

$(MACOS_RAYLIB):
	mkdir -p ./libs/native/osx || true
	curl -fsSL https://github.com/raysan5/raylib/releases/download/6.0/raylib-6.0_macos.tar.gz \
		| tar -xzO raylib-6.0_macos/lib/libraylib.6.0.0.dylib > $(MACOS_RAYLIB).tmp
	mv $(MACOS_RAYLIB).tmp $(MACOS_RAYLIB)

debug-macos: $(addprefix debug-macos-,$(MACOS_ARCHS))

debug-macos-%: $(MACOS_RAYLIB)
	dotnet build -o $(BUILD_DIR)macos-$*/ -f net10.0 -r osx-$* CalculatorDesktop /p:MACOS="1" /p:DEBUG="1" -p:UseMonoRuntime=false

release-macos: $(foreach arch,$(MACOS_ARCHS),$(addprefix $(BUILD_DIR)macos-$(arch)/,CalculatorDesktop Calculator.app))

$(BUILD_DIR)macos-%/CalculatorDesktop: $(SOURCES) $(MACOS_RAYLIB)
	$(CLEAN_OBJ) $(BUILD_DIR)macos-$*/
	dotnet publish -o $(BUILD_DIR)macos-$*/ -f net10.0 -r osx-$* -c Release CalculatorDesktop /p:MACOS="1" -p:UseMonoRuntime=false

# Signing the whole bundle seals the Info.plist and the icon
# Zipped here, a pattern rule can't name the zip after the arch
$(BUILD_DIR)macos-%/Calculator.app: $(BUILD_DIR)macos-%/CalculatorDesktop CalculatorDesktop/macos/Info.plist CalculatorDesktop/macos/AppIcon.icns Calculator/Calculator.cs
	rm -rf $@
	mkdir -p $@/Contents/MacOS $@/Contents/Resources
	cp $< $@/Contents/MacOS/CalculatorDesktop
	cp CalculatorDesktop/macos/AppIcon.icns $@/Contents/Resources/AppIcon.icns
	sed 's/@VERSION@/$(MACOS_VERSION)/g' CalculatorDesktop/macos/Info.plist > $@/Contents/Info.plist
	rcodesign sign $@
	touch $@
	rm -f $(BUILD_DIR)macos-$*/Calculator-macos-$*.zip
	cd $(BUILD_DIR)macos-$*/ && zip -qr Calculator-macos-$*.zip Calculator.app

# Windows
raylib-windows-mingw: $(WINDOWS_RAYLIB)

$(WINDOWS_RAYLIB):
	$(MAKE) -C raylib/src clean
	cd raylib/src && \
	x86_64-w64-mingw32-windres raylib.dll.rc -O coff -o raylib.dll.rc.data
	$(MAKE) -C raylib/src PLATFORM=PLATFORM_DESKTOP RAYLIB_LIBTYPE=SHARED \
		OS=Windows_NT CC=x86_64-w64-mingw32-gcc AR=x86_64-w64-mingw32-ar \
		LDFLAGS="-static -static-libgcc -static-libstdc++" -j$(NPROC)
	mkdir -p ./libs/native/win-x64 || true
	cp ./raylib/src/raylib.dll $(WINDOWS_RAYLIB)

debug-windows: $(WINDOWS_RAYLIB)
	dotnet build -o $(WINDOWS_OUT) -f net10.0-windows -r win-x64 CalculatorDesktop /p:DEBUG="1" -p:UseMonoRuntime=false

release-windows: $(WINDOWS_OUT)CalculatorDesktop.exe

$(WINDOWS_OUT)CalculatorDesktop.exe: $(SOURCES) $(WINDOWS_RAYLIB)
	$(CLEAN_OBJ) $(WINDOWS_OUT)
	dotnet publish -o $(WINDOWS_OUT) -f net10.0-windows -r win-x64 -c Release CalculatorDesktop -p:UseMonoRuntime=false

# Android
raylib-android: $(ANDROID_RAYLIB)

# Always build the ABIs in parallel, without needing -j
$(ANDROID_RAYLIB) &: android.patch build-raylib.sh
	$(MAKE) -j$(words $(ANDROID_ABIS)) $(addprefix raylib-android-,$(ANDROID_ABIS))

raylib-android-%:
	NPROC=$(NPROC) ./build-raylib.sh $* > /dev/null

debug-android: $(ANDROID_RAYLIB)
	dotnet publish -o $(ANDROID_OUT) -c Release CalculatorAndroid /p:DEBUG="1"

release-android: $(ANDROID_OUT)com.lucasta.calculator-Signed.apk

# touch the apk to give it a timestamp
$(ANDROID_OUT)com.lucasta.calculator-Signed.apk: $(SOURCES) $(ANDROID_SOURCES) $(ANDROID_RAYLIB)
	$(CLEAN_OBJ) $(ANDROID_OUT)
	dotnet publish -o $(ANDROID_OUT) -c Release CalculatorAndroid
	touch $(ANDROID_OUT)com.lucasta.calculator-Signed.apk

run-android: $(ANDROID_OUT)com.lucasta.calculator-Signed.apk
	adb install -r $(ANDROID_OUT)com.lucasta.calculator-Signed.apk
	adb shell am start -n com.lucasta.calculator/com.lucasta.calculator.MainActivity
