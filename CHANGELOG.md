# Changelog

## 2.2.1 — 2027-01-02

- Refreshed release (Android build 243) adds Linux server monitoring to all three clients. Check CPU, memory, root filesystem, load and uptime on demand or every 15 seconds. Usage at 90% or higher is highlighted.

- Linux adds server import previews, filtered group connections, a separate grid for up to nine SSH terminals, pinned tabs, regex search, reviewed group paste and screen comparison.
- Linux adds local, remote and SOCKS5 SSH tunnels plus an SFTP editor for small UTF-8 files with conflict checks and read-back verification.
- Windows and Android add filtered group login, paste previews for hidden characters, match counts and excerpt navigation.
- All clients recognize prod and production tags for additional paste and close prompts. Linux also prompts before production uploads and editor replacements.

## 2.2.0 — 2027-01-02

- Add Windows and Android clients with tabbed SSH sessions, SFTP and optional device-backed password storage.
- Add Android background session notifications, a session switcher and extra terminal keys.
- Add server favorites, tags, address entry and multi-field search.
- Support terminal history search, per-tab fonts and multiline paste review on Linux.
- Add Fedora, Arch Linux and AppImage packages and fix startup on systems without the OpenSSL legacy provider.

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
