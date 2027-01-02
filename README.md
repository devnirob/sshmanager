# SSH Manager

SSH Manager brings SSH terminals, SFTP transfers and Linux server monitoring into one workspace on Linux, Windows and Android. Save connection details locally, organize servers with tags and favorites, and open multiple sessions in separate tabs.

[Download 2.2.1](https://github.com/devnirob/sshmanager/releases/tag/v2.2.1) · [Installation](#installation) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)

![Monitoring six demo servers with a root disk warning on Database](docs/monitoring.png)

*Screenshots show the Linux client with sample servers and data.*

## Monitor Linux servers

- **Linux desktop** — Open **Monitoring → Select servers**. Choose saved profiles and confirm. Use the library search to narrow the list. Monitoring opens separate SSH connections. Verify unfamiliar host keys through SFTP first. Use **Refresh** to retry failed servers or **Stop** to disconnect monitoring.
- **Windows and Android** — Connect first, then tap the heart monitor icon in the top bar and choose **Refresh**. This uses your open connections. Close the monitoring page to stop polling.

Enable **Every 15 seconds** for automatic readings. CPU usage is sampled over one second. Memory and root disk usage, one-minute load average and uptime come from the remote system. Orange indicates at least 90% usage. Monitoring requires SSH command access, Linux /proc, awk, sleep and df. No agent installation is required.

**Already installed 2.2.1?** Download the refreshed packages below. Linux package managers may require a reinstall because the version is unchanged. The Android update is build 243.

## Installation

| Platform | Package | Requirements |
| --- | --- | --- |
| Debian / Ubuntu | [Download .deb](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/ssh-manager_2.2.1_amd64.deb) | x86-64, glibc 2.39+ |
| Fedora | [Download .rpm](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/ssh-manager-2.2.1-1.x86_64.rpm) | x86-64, glibc 2.39+, preview |
| Arch Linux | [Download .pkg.tar.zst](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/ssh-manager-2.2.1-1-x86_64.pkg.tar.zst) | x86-64, glibc 2.39+, preview |
| Other Linux desktops | [Download AppImage](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/SSH-Manager-2.2.1-x86_64.AppImage) | x86-64, glibc 2.39+ |
| Windows | [Download setup.exe](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/SSH-Manager-2.2.1-Windows-x64-Setup.exe) · [ZIP](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/SSH-Manager-2.2.1-Windows-x64.zip) | Windows x64, unsigned preview |
| Android | [Download APK](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/SSH-Manager-2.2.1-Android.apk) | Android 7+ on ARM64, ARMv7 or x86-64, preview |

For the Windows ZIP, extract the entire archive and run `sshmanager.exe`. Settings still use your Windows profile. The installer and ZIP are unsigned.

Download the [SHA-256 checksums](https://github.com/devnirob/sshmanager/releases/download/v2.2.1/SHA256SUMS) beside your package. On Linux use `sha256sum --check --ignore-missing SHA256SUMS`. On Windows use PowerShell’s `Get-FileHash` and compare the result. Install only packages you trust.

<details>
<summary>Linux installation commands</summary>

Choose one method from your downloads folder.

```sh
# Debian or Ubuntu
sudo apt install ./ssh-manager_2.2.1_amd64.deb

# Fedora
sudo dnf install ./ssh-manager-2.2.1-1.x86_64.rpm

# Arch
sudo pacman -U ./ssh-manager-2.2.1-1-x86_64.pkg.tar.zst

# AppImage, without a system install
chmod +x SSH-Manager-2.2.1-x86_64.AppImage
./SSH-Manager-2.2.1-x86_64.AppImage
```

If FUSE is unavailable, use `./SSH-Manager-2.2.1-x86_64.AppImage --appimage-extract-and-run`. For offline Debian installation, add `--no-install-recommends` to skip the optional GNOME Keyring package. Run `sshmanager --check` after installing a system package to check runtime dependencies.

</details>

## Connect to a server

1. Add a server with its hostname, username and SSH port. You can also use an address such as `deploy@web.example.org:2222`.
2. Choose **SSH** for a terminal or **SFTP** for files. Enter your password or select a private key.
3. Verify the host fingerprint with your server administrator before trusting a new host.

On Windows and Android, **Save password** stores credentials on this device after a successful login. SSH and SFTP share the saved password for the same username, host and port. Use **Forget password** in the server menu to remove it. Private key passphrases remain in memory for the session. Linux uses the desktop keyring when available.

![Server details and library in SSH Manager](docs/library.png)

## Working with several servers

![SSH terminals with group paste, screen comparison and tunnel controls](docs/terminal.png)

On Linux, choose **Import** to preview MobaXterm SSH bookmarks, PuTTY registry exports, SecureCRT SSH2 INI files, simple OpenSSH Host blocks or CSV with a header such as `name,host,user,port,tags`. Use explicit usernames. Imports skip duplicate endpoints and ignore credentials, gateways, includes and executable directives. Review addresses before connecting. MobaXterm folders become tags.

Filter the library by tag. **Open group** on Linux lets you choose saved servers. **Grid** opens up to nine new sessions in another window. On Windows and Android, search for two or more servers and choose **Open SSH tabs**. Logins run one at a time. Cancelling or failing a login stops the sequence.

Use `prod` or `production` as a separate tag. Reconnect after changing tags. The app's Paste action asks before inserting text into these sessions. These reminders do not cover direct typing or every OS input method.

On Linux, **Group paste** sends one reviewed line to selected tabs without pressing Enter. Check the prompt in each tab first. **Compare screens** groups identical visible terminal screens, including prompts. The star on a tab pins it until you unpin or quit. **Tunnel** uses the selected saved profile and requests a loopback listener. Remote binding depends on server policy. Tunnel sessions ignore SSH config files. Close the tab to stop forwarding.

Right-click an SFTP file on Linux to view or edit UTF-8 text up to 1 MiB. Saving requires a writable directory, matching ownership and server support for POSIX rename. Replacement can change hard links and extended attributes. The editor checks for concurrent changes before replacement but cannot lock out another writer.

## Platform features

| Feature | Linux | Windows | Android |
| --- | --- | --- | --- |
| Linux server monitoring | Saved profiles | Open sessions | Open sessions |
| Terminal tabs, search and text selection | Yes | Yes | Yes |
| Password and private key authentication | Yes | Yes | Yes |
| File transfers | Dual pane | Dual pane on wide screens | System file picker |
| Folder transfers, jump hosts and SSH agent | Yes | No | No |

![Local and remote directories in the Linux SFTP browser](docs/files.png)

### Android sessions

Tap the session name to switch terminals. Swipe the extra keys for clipboard controls, font size and function keys. Allow notifications to return to active sessions from the notification shade.

The optional wake lock lasts up to one hour and increases battery use. Closing the last session stops the background service. Network changes, device power settings and removing the app from recent tasks can interrupt connections.

## Development

- [Build on Linux](docs/build.md)
- [Build for Windows and Android](portable/README.md)
- [Contributing](CONTRIBUTING.md)
- [Report an issue](https://github.com/devnirob/sshmanager/issues/new/choose)

SSH Manager is distributed under the [MIT license](LICENSE). Bundled libraries and fonts retain their own licenses.
