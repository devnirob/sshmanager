# Windows and Android builds

Use Flutter 3.50.4, Rust stable and the checked-in dependency lockfile. Run commands from this directory. Passwords can be saved after successful authentication using flutter_secure_storage. Key passphrases stay in memory. Shared preferences hold saved server details and host key pins. The Rust library checks hostnames and filenames before passing them to the platform.

## Windows x64

Follow [the Windows workflow](../.github/workflows/windows.yml) on a Windows machine with Visual Studio C++ desktop tools and Inno Setup 6. Keep sshcore.dll alongside sshmanager.exe in the release folder. The installer includes the whole Flutter bundle.

## Android

Use JDK 21, Android SDK 36 and NDK 28.2.13676358 on Linux. Set ANDROID_HOME to your SDK folder. Add Rust targets and compile the library before building the APK.

```sh
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
bash native/build-android.sh
flutter pub get --enforce-lockfile
flutter test
flutter build apk --release
```

For your own release, set SSHMANAGER_SIGNING_DIR to a private directory outside the checkout containing release.p12 (PKCS12 alias sshmanager) and a password file named password for both the store and key. Keep both private and back them up. Only the original signing key can issue upgrades to an installed APK.

Run Rust tests with `rustc --edition=2021 --test native/core.rs -o /tmp/check-core && /tmp/check-core`.
