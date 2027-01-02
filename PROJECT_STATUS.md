# Release maintenance

SSH Manager 2.2.0 ships Linux packages, a Windows installer and ZIP, and a signed Android APK. The Android version code is 241. Future builds must use a higher code and the same signing identity.

## Verification

- Run the Linux suite with GTK, VTE and the private runtime available. Follow [the build guide](docs/build.md) for package checks.
- Run Dart analysis and Flutter tests under [portable](portable/README.md). Test credential storage on the target OS with a disposable account.
- Put the seven packages and Debian checksum in `dist`. Run `python3 tools/release_checks.py 2.2.0` before upload and repeat with `--published` afterward.
- Check the Windows startup job and the three Linux installation jobs. Test Android notification controls with a live session and the screen locked.

See the [feature comparison](docs/comparison.md) for platform gaps and upcoming work.
