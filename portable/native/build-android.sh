#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tools="${ANDROID_NDK_HOME:-${ANDROID_HOME}/ndk/28.2.13676358}/toolchains/llvm/prebuilt/linux-x86_64/bin"
build() {
    local target="$1" abi="$2" compiler="$3"
    local dir="android/app/src/main/jniLibs/$abi"
    mkdir -p "$dir"
    rustc --edition=2021 native/core.rs -O --crate-type cdylib --target "$target" \
        -C linker="$tools/${compiler}24-clang" -C link-arg=-Wl,-z,max-page-size=16384 \
        -C strip=symbols -o "$dir/libsshcore.so"
}
build aarch64-linux-android arm64-v8a aarch64-linux-android
build armv7-linux-androideabi armeabi-v7a armv7a-linux-androideabi
build x86_64-linux-android x86_64 x86_64-linux-android
