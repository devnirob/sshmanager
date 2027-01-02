# SSH Manager

**Tabbed SSH terminals and SFTP in one app for Linux, Windows and Android.** Save a server once, open a shell, and browse its files without retyping the connection details. No SSH Manager account or cloud sync required.

[Download 2.4.0](https://github.com/devnirob/sshmanager/releases/tag/v2.4.0) · [First connection](#first-connection) · [Copy from tmux and Codex](#copy-from-tmux-and-codex) · [Report a problem](https://github.com/devnirob/sshmanager/issues/new) · [বাংলা](docs/bn.md)

![SSH Manager on Linux showing two separate SSH tabs, a searchable server library and terminal search](docs/terminal.png)

**Copy a long answer from a terminal.** Open Read & copy to select text even when tmux owns the mouse. On Linux, include local scrollback and search the snapshot. On Android and Windows, filter a response down to matching lines and their context.

## Download

Version 2.4.0 updates Android and Windows. Linux packages remain at 2.3.0.

| Platform | Package | Requirements |
| --- | --- | --- |
| Debian / Ubuntu | [Download .deb](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/ssh-manager_2.3.0_amd64.deb) | x86-64, glibc 2.39+ |
| Fedora | [Download .rpm](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/ssh-manager-2.3.0-1.x86_64.rpm) | x86-64, glibc 2.39+, preview |
| Arch Linux | [Download .pkg.tar.zst](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/ssh-manager-2.3.0-1-x86_64.pkg.tar.zst) | x86-64, glibc 2.39+, preview |
| Other Linux desktops | [Download AppImage](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/SSH-Manager-2.3.0-x86_64.AppImage) | x86-64, glibc 2.39+ |
| Windows | [Download setup.exe](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/SSH-Manager-2.4.0-Windows-x64-Setup.exe) · [ZIP](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/SSH-Manager-2.4.0-Windows-x64.zip) | Windows x64, unsigned preview |
| Android | [Download APK](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/SSH-Manager-2.4.0-Android.apk) | Android 7+ on ARM64, ARMv7 or x86-64, preview |

For the Windows ZIP, extract the entire archive and run `sshmanager.exe`. Settings still use your Windows profile. The installer and ZIP are unsigned.

Download the [SHA-256 checksums](https://github.com/devnirob/sshmanager/releases/download/v2.4.0/SHA256SUMS) beside your package. On Linux use `sha256sum --check --ignore-missing SHA256SUMS`. On Windows use PowerShell’s `Get-FileHash` and compare the result. Install only packages you trust.

<details>
<summary>Linux installation commands</summary>

Choose one method from your downloads folder.

```sh
# Debian or Ubuntu
sudo apt install ./ssh-manager_2.3.0_amd64.deb

# Fedora
sudo dnf install ./ssh-manager-2.3.0-1.x86_64.rpm

# Arch
sudo pacman -U ./ssh-manager-2.3.0-1-x86_64.pkg.tar.zst

# AppImage, without a system install
chmod +x SSH-Manager-2.3.0-x86_64.AppImage
./SSH-Manager-2.3.0-x86_64.AppImage
```

If FUSE is unavailable, use `./SSH-Manager-2.3.0-x86_64.AppImage --appimage-extract-and-run`. For offline Debian installation, add `--no-install-recommends` to skip the optional GNOME Keyring package. Run `sshmanager --check` after installing a system package to check runtime dependencies.

</details>

## Android terminal and background sessions

Use the menu to return to servers, or tap the session name to switch tabs. Swipe the extra keys horizontally for copy, paste, keyboard, font size and function keys. Ctrl and Alt apply to the next input.

Allow notifications when the first connection opens. Tap the notification to return. **Wake lock** requests up to one hour of CPU time with the screen off and uses more battery. Release it early from the same notification. Closing the last session stops the service. Removing the task, Android power management or network changes may interrupt sessions. Use tmux for long jobs.

## Saved passwords on Android and Windows

Select **Save password** at connection time. After successful password authentication, SSH and SFTP can reuse it on this device. Anyone using your unlocked account may connect. The password is stored with flutter_secure_storage, separately from profile data. Profiles for the same user, host and port share the password. Saved credentials require the same trusted host fingerprint. Use the server menu → **Forget password** to remove it.

## First connection

1. On Linux, click **Add from SSH address** and enter an address such as `deploy@web.example.org:2222`. On Windows or Android, choose **Add server** and use **Paste user@host:port** or enter the fields separately. IPv6 addresses with a port use brackets, as in `deploy@[2001:db8::1]:2222`. Replace the example with a server you manage.
2. Save a name and tags like `staging, web`. Mark **Favorite** to keep frequently used servers at the top. Search for `web 2222` to match both fields.
3. Choose **Open SSH** for a terminal or **Browse Files** for SFTP. On Windows and Android use **SSH** or **SFTP** and enter your password or choose a private key. Verify first-use host fingerprints through a trusted channel.
4. Open another tab to work on a second machine without interrupting the first. On Linux **Duplicate tab** opens another connection to the active tab’s server, even if you’ve selected a different library entry.

![Linux server details with a favorite, tags, SSH agent and jump host settings](docs/library.png)

## Copy from tmux and Codex

When a terminal program captures mouse input, hold **Shift** while dragging and press **Ctrl+Shift+C** on Linux. If the selection still disappears, use **Read & copy** or **Ctrl+Shift+R**. This freezes the visible screen in a separate selectable view. It does not run a command on your server. Select **Include scrollback** to search up to 20,000 local terminal rows. Press Enter to select the next match. **Copy snapshot** copies the entire selected scope. For output held only in tmux, scroll inside tmux first. SSH Manager cannot read private history from a remote multiplexer.

On Linux the font button changes the fixed-width font in the current tab. Zoom reset returns to the chosen size. The Paste button, Ctrl+Shift+V and Shift+Insert ask for confirmation when the clipboard contains newlines, control characters or directional overrides. Review the preview before pasting.

On Windows and Android, tap the copy icon to read the selection or current terminal buffer. Use **Filter lines** to find text. Toggle the context icon to keep or discard three lines on either side. Separate excerpts have an ellipsis between them. **Copy displayed text** includes these separators. The reader lays out Unicode text as paragraphs, which helps with Bangla and other scripts that can look uneven in fixed-width terminal cells. Check the selection for secrets before sharing it.

| Linux terminal action | Shortcut |
| --- | --- |
| Search scrollback, then Next or Previous | Ctrl+Shift+F |
| Copy selection or open the reader | Ctrl+Shift+C |
| Read and copy the visible screen | Ctrl+Shift+R |
| Paste | Ctrl+Shift+V |

## SFTP file transfers

![Linux dual-pane SFTP file manager with local website files and the remote web folder](docs/files.png)

All screenshots show the Linux app with sample data. **Linux** supports multiple selections, directory transfers, rename, progress and ETA. Double-click a local file to open it or a remote file to download it. Right-click for more actions. Remote deletion is permanent.

**Windows** shows local and remote panes when the window is wide enough. Choose a local folder and click a file to upload or download. **Android** uses the system file picker. Both clients can filter the current folder by name and toggle dotfiles with the eye icon. The preview clients support individual files, folder creation, rename, copy path and delete. Use a new name when an existing file would conflict.

## Which edition should I use?

The Linux edition uses GTK, VTE, OpenSSH and Paramiko. It offers an alternative to switching between a terminal and a FileZilla-style file manager, with saved jump hosts, SSH agent support, a desktop keyring, per-tab zoom and three themes.

Windows and Android use Flutter, DartSSH2, xterm.dart and a Rust validation library. Use the sun or moon to switch the app between light and dark mode. The terminal stays dark. Scroll the terminal key bar horizontally for Alt, Home, End, Page Up, Page Down and F1–F12. They include live terminal tabs, SFTP sessions, profile search, favorites, key authentication and saved host fingerprints. They do not yet include the Linux keyring, agent, jump hosts or recursive folder transfers. Key passphrases remain session-only. These are early builds. Try them on a test server first.

## Privacy and host keys

Profiles are local. Keep passwords and private keys out of notes and tags. On Linux, profiles and settings live under `~/.config/sshmanager/`. Password saving needs an unlocked Secret Service keyring. Without one, profile details can still be saved. Linux SSH uses OpenSSH’s accept-new policy. Linux SFTP asks before accepting an unknown fingerprint and stores trusted keys in the app’s known_hosts file. Windows and Android ask on first use and block changed host keys. See [security reporting](SECURITY.md).

## Help improve SSH Manager

If you hit a problem, [open an issue](https://github.com/devnirob/sshmanager/issues/new) with your OS, package, version and steps to reproduce it. Remove credentials, hostnames and private terminal output. Feedback from Fedora, Arch, Windows and Android users is especially helpful.

If SSH Manager has earned a place in your workflow, a GitHub star helps others find it.

## Build and contribute

- [Feature comparison and roadmap](docs/comparison.md) · [Contributing](CONTRIBUTING.md)
- [Linux build and test guide](docs/build.md)
- [Windows and Android build guide](portable/README.md)
- [Release notes](CHANGELOG.md) · [MIT license](LICENSE)

Third-party libraries and fonts retain their own licenses. Linux packages include notices under `/usr/share/doc/ssh-manager/third-party/`.
