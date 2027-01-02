# SSH Manager handoff

## Release line

- 2.4.0 updates Windows and Android. Password storage is opt-in, scoped to the trusted endpoint and account. Android has a live-session service, a one-hour wake lock option and three pages of terminal keys. Linux binaries remain at 2.3.0. Use `python3 tools/release_checks.py 2.4.0 --linux-version 2.3.0` for this release.
  Nine Flutter tests and Dart analysis passed. Windows startup passed on [CI](https://github.com/devnirob/sshmanager/actions/runs/53256220512). The Android 2.4.0 upgrade, launch and installed digest were verified. Test live authentication, secure storage and lock-screen behavior with a disposable account next.

- [2.2.1](https://github.com/devnirob/sshmanager/releases/tag/v2.2.1) fixed missing OpenSSL legacy provider startup. [Clean installation checks](https://github.com/devnirob/sshmanager/actions/runs/53178534174) passed on Ubuntu 24.04, Fedora and Arch.
- [2.3.0](https://github.com/devnirob/sshmanager/releases/tag/v2.3.0) adds searchable Linux scrollback snapshots, per-tab fonts and paste review. Windows and Android add contextual excerpts, extra keys, light mode, SSH address paste and SFTP filtering. Profile formats are unchanged.
- [Windows CI](https://github.com/devnirob/sshmanager/actions/runs/53178893812) tested startup before packaging. Installer and ZIP are unsigned. The signed Android update installed over 2.2.0 and launched on a physical phone. Neither preview has full Linux feature parity.

All nine 2.3.0 assets matched GitHub SHA-256 digests. [Fedora, Arch and Ubuntu passed](https://github.com/devnirob/sshmanager/actions/runs/53179658975). AppImage extract-and-run launched locally. Tests passed on Linux (38), Flutter (6) and Rust (1). The installed Android APK matched the release hash. Flutter analysis reported six Material import deprecations and one asynchronous context lint in the paste-address handler.

## How to continue

1. Start with [the comparison and roadmap](docs/comparison.md). Prioritize a disposable-server Android connection, keyboard and SFTP test. Check Windows ZIP startup on a clean VM. Migrate deprecated Flutter Material imports and update the Windows Actions versions after compatibility checks.
2. Follow [Linux](docs/build.md) and [portable](portable/README.md) build instructions. Run Linux tests with VTE installed or the private runtime. Keep the Android signing identity outside the checkout. Never include signing files in artifacts.
3. For 2.3 and later, put the seven binaries and Debian checksum in dist. Run `python3 tools/release_checks.py 2.3.0` with the intended version. Upload only that version's assets plus SHA256SUMS. Repeat with `--published` to verify GitHub digests. Check the release-triggered Linux jobs and update this file with results.

The clients use separate GTK/VTE and Flutter implementations. Authentication, clipboard behavior and profile compatibility need tests on each one. The reader can only show history retained locally. It never runs a remote tmux capture command.
