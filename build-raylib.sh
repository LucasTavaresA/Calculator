#!/usr/bin/env sh
set -e

ANDROID_ABI="$1"
ROOT="$(cd "$(dirname "$0")" && pwd)"

case "$ANDROID_ABI" in
	arm64-v8a)
		ABI="arm64"
		;;
	armeabi-v7a)
		ABI="arm"
		;;
	x86)
		ABI="x86"
		;;
	x86_64)
		ABI="x86_64"
		;;
	*)
		echo "unknown ABI: $ANDROID_ABI" >&2
		exit 1
		;;
esac

if [ -z "$ANDROID_NDK" ]; then
	echo "ANDROID_NDK is not set" >&2
	exit 1
fi
if [ ! -d "$ANDROID_NDK" ]; then
	echo "android NDK not found at '$ANDROID_NDK'" >&2
	exit 1
fi

BUILD_DIR="$ROOT/build/raylib-android/$ANDROID_ABI"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

cp -r "$ROOT/raylib/src" "$BUILD_DIR/src"

cd "$BUILD_DIR/src"

# Remove desktop build output
make clean
patch platforms/rcore_android.c < "$ROOT/android.patch"

make TARGET_PLATFORM=PLATFORM_ANDROID \
	ANDROID_NDK="$ANDROID_NDK" \
	ANDROID_ARCH="$ABI" \
	ANDROID_API_VERSION=21 \
	RAYLIB_LIBTYPE=SHARED \
	CUSTOM_LDFLAGS="-Wl,-z,max-page-size=16384" \
	-j"${NPROC:-$(nproc)}"

mkdir -p "$ROOT/CalculatorAndroid/Native/$ANDROID_ABI"
cp libraylib.[0-9]*.so "$ROOT/CalculatorAndroid/Native/$ANDROID_ABI/libraylib.so"
