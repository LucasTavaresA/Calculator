.DEFAULT_GOAL := help
CONTAINER ?= docker
BUILD_DIR ?= ./build/
NPROC ?= $$(nproc)

LINUX_RAYLIB := ./libs/native/linux-x64/libraylib.so
WINDOWS_RAYLIB := ./libs/native/win-x64/raylib.dll
ANDROID_RAYLIB := $(foreach abi,arm64-v8a armeabi-v7a x86 x86_64,./CalculatorAndroid/Native/$(abi)/libraylib.so)

SOURCES := Directory.Build.props CalculatorAndroid/Resources/mipmap-xxxhdpi/appicon.png \
	$(shell find Calculator CalculatorDesktop raylib-cs/Raylib-cs \( -name bin -o -name obj \) -prune -o -type f -print)
ANDROID_SOURCES := $(shell find CalculatorAndroid \( -name bin -o -name obj -o -name Native \) -prune -o -type f -print)

help:
	@echo "Usage:"
	@echo "  make run"
	@echo ""
	@echo "  [debug|release]-[linux|macos|windows|android]"
	@echo "  raylib-[linux|windows-mingw|android]  Build raylib"
	@echo "  release-debian                        Linux release built in a debian container"
	@echo "  run"
	@echo "  run-android                           Install and run APK on connected device"
	@echo "  clean                                 Remove build files"

run: $(BUILD_DIR)CalculatorDesktop
	$(BUILD_DIR)CalculatorDesktop

run-wine: $(BUILD_DIR)CalculatorDesktop.exe
	wine $(BUILD_DIR)CalculatorDesktop.exe

clean:
	rm -rf ./**/bin/ ./**/obj/ $(BUILD_DIR)

# Linux
raylib-linux: $(LINUX_RAYLIB)

$(LINUX_RAYLIB):
	$(MAKE) -C raylib/src clean
	$(MAKE) -C raylib/src PLATFORM=PLATFORM_DESKTOP RAYLIB_LIBTYPE=SHARED -j$(NPROC)
	mkdir -p ./libs/native/linux-x64 || true
	cp ./raylib/src/libraylib.so.6.0.0 $(LINUX_RAYLIB)

debug-linux: $(LINUX_RAYLIB)
	dotnet build -o $(BUILD_DIR) -f net10.0 CalculatorDesktop /p:DEBUG="1"

release-linux: $(BUILD_DIR)CalculatorDesktop

$(BUILD_DIR)CalculatorDesktop: $(SOURCES) $(LINUX_RAYLIB)
	$(MAKE) clean
	dotnet publish -o $(BUILD_DIR) -f net10.0 -c Release CalculatorDesktop

release-debian: clean
	$(CONTAINER) build -t calc-debian .
	$(CONTAINER) rm -f calc-debian-container
	$(CONTAINER) create --name calc-debian-container calc-debian
	mkdir -p $(BUILD_DIR) || true
	$(CONTAINER) cp calc-debian-container:/Calculator/build/CalculatorDesktop $(BUILD_DIR)CalculatorDesktop
	$(CONTAINER) rm -f calc-debian-container
	$(CONTAINER) rmi -f calc-debian

# macos
debug-macos:
	dotnet build -o $(BUILD_DIR) -f net10.0-macos -r osx-x64 CalculatorDesktop /p:DEBUG="1"

release-macos: clean
	dotnet publish -o $(BUILD_DIR) -f net10.0-macos -r osx-x64 -c Release CalculatorDesktop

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
	dotnet build -o $(BUILD_DIR) -f net10.0-windows -r win-x64 CalculatorDesktop /p:DEBUG="1" -p:UseMonoRuntime=false

release-windows: $(BUILD_DIR)CalculatorDesktop.exe

$(BUILD_DIR)CalculatorDesktop.exe: $(SOURCES) $(WINDOWS_RAYLIB)
	$(MAKE) clean
	dotnet publish -o $(BUILD_DIR) -f net10.0-windows -r win-x64 -c Release CalculatorDesktop -p:UseMonoRuntime=false

# Android
raylib-android: $(ANDROID_RAYLIB)

$(ANDROID_RAYLIB) &: android.patch build-raylib.sh
	rm -rf /tmp/raylib-android-builds
	mkdir -p /tmp/raylib-android-builds
	patch -N ./raylib/src/platforms/rcore_android.c <android.patch || true
	$(MAKE) -C raylib/src clean
	./build-raylib.sh arm64 > /dev/null & \
	./build-raylib.sh arm > /dev/null & \
	./build-raylib.sh x86 > /dev/null & \
	./build-raylib.sh x86_64 > /dev/null & \
	wait
	patch -R ./raylib/src/platforms/rcore_android.c <android.patch

debug-android: $(ANDROID_RAYLIB)
	dotnet publish -o $(BUILD_DIR) -c Release CalculatorAndroid /p:DEBUG="1"

release-android: $(BUILD_DIR)com.lucasta.calculator-Signed.apk

# touch the apk to give it a timestamp
$(BUILD_DIR)com.lucasta.calculator-Signed.apk: $(SOURCES) $(ANDROID_SOURCES) $(ANDROID_RAYLIB)
	$(MAKE) clean
	dotnet publish -o $(BUILD_DIR) -c Release CalculatorAndroid
	touch $(BUILD_DIR)com.lucasta.calculator-Signed.apk

run-android: $(BUILD_DIR)com.lucasta.calculator-Signed.apk
	adb install -r $(BUILD_DIR)com.lucasta.calculator-Signed.apk
	adb shell am start -n com.lucasta.calculator/com.lucasta.calculator.MainActivity
