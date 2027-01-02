# Changelog

## 2.4.0 — 2027-01-02

- Opt in to saving SSH and SFTP passwords on Android and Windows. Forget saved passwords from the server menu.
- Use a compact black terminal and swipeable extra keys on Android. Return through the active session notification and optionally request a one-hour wake lock.
- Linux packages are unchanged from 2.3.0.

## 2.3.0 — 2027-01-02

- Search Linux reader snapshots with optional local scrollback, choose a fixed-width font per tab and review multiline pastes.
- Filter Windows and Android terminal output with surrounding lines. Add Alt, navigation and function keys.
- Paste SSH addresses into new profiles, switch app themes and filter remote folders on Windows and Android.
- Offer a Windows ZIP alongside the installer. Windows and Android remain previews.

## 2.2.1 — 2027-01-02

- Fix Linux startup on Fedora and Arch when the legacy OpenSSL provider is absent.
- Windows and Android retain the verified 2.2.0 builds.

## 2.2.0 — 2027-01-01

- Introduce Windows and Android previews with Flutter terminals, SFTP and Rust input validation.
- Add Linux RPM, Arch and AppImage builds alongside Debian.
- Add a selectable screen reader for tmux, Codex and complex scripts, bundle Noto fonts and refresh dark mode.
- Create a profile from an SSH address, pin favorites and search tags, notes or ports.
- Duplicate SSH or SFTP tabs. Search terminal history, adjust text size per tab and copy the selected server address.
- Preserve unsaved edits while filtering the library. License SSH Manager under MIT.

## 2.1.3 — 2027-01-01

- Allow profile saves and SSH and SFTP connections when the desktop keyring is unavailable.
- Use the desktop monospace font for evenly spaced terminal text.

## 2.1.2 — 2026-09-21

- Restore the VTE shared-library symlink in the offline runtime so SSH terminal
  tabs open on systems without a separately installed VTE package.
- Make the package self-check verify that the VTE terminal type can load.
- Report terminal construction failures in the status bar instead of leaving a
  tab button that appears unresponsive.

## 2.1.1 — 2026-09-10

- Fix the New SSH Tab action so it saves and validates the current server form
  before opening a connection, matching the Open SSH action.
- Apply the same current-form handling to New SFTP Tab.

## 2.1.0 — 2026-09-04

- Add a persistent SFTP transfer panel with the active filename, per-file bytes,
  overall percentage, completed file count, remaining bytes, speed, and ETA.
- Speed up batches of small files with up to four SFTP channels per connection.
- Remove Paramiko's redundant post-upload `stat` round trip while retaining SFTP
  write acknowledgements, and enable bounded download prefetching.
- Throttle progress rendering so large batches do not flood the GTK event queue.
- Make the main Refresh Both action reload both current local and remote folders.

## 2.0.1 — 2026-09-04

- Fix password SSH sessions ending with encoded status 1280 because the secure
  password pipe was not mapped to the descriptor read by `sshpass`.
- Show the decoded SSH exit code and a clear saved-password message when
  authentication is rejected.

## 2.0.0 — 2026-09-03

- Add independent, closable tabs for concurrent SSH terminals and SFTP sessions.
- Add local file opening/editing and double-click behavior in the SFTP browser.
- Add local and remote right-click context menus with file-manager actions.
- Normalize single, multiple, and cross-pane selection behavior.
- Require explicit confirmation of new SFTP host-key fingerprints.
- Prevent server-controlled download path traversal and symbolic-link overwrites.
- Validate SSH connection fields before constructing commands.
- Keep an intentionally unsaved password available to the current session without persisting it.
- Replace the tiny dependency-only package with a private offline runtime bundle.
- Add AppStream metadata, search-focused desktop metadata, security guidance, and expanded documentation.
