# SSH Manager feature comparison and roadmap

Reviewed January 2027 against upstream documentation. Features below are selected examples from upstream, with no performance ranking. SSH Manager 2.3 focuses on copying terminal output, finding files and moving between a phone and a desktop. Data stays local to each device.

## MobaRust in detail

The [source snapshot](https://github.com/OthmaneBlial/MobaRust/tree/db32e98) uses a React and xterm.js desktop UI with Tauri and separate Rust crates for protocols, storage and the vault. The source tree is ahead of the [0.3.1 desktop preview](https://github.com/OthmaneBlial/MobaRust/releases/tag/v0.3.1). Treat the [feature list](https://github.com/OthmaneBlial/MobaRust#what-is-in-the-window) as a description of development work, not a test of that binary.

| Workflow | Upstream evidence | SSH Manager and the next useful step |
| --- | --- | --- |
| Watch multiple machines | [Grid and file panel](https://github.com/OthmaneBlial/MobaRust/blob/db32e98/site/media/terminals.webp), workspace restore and opt-in broadcast | We have tabs and duplicate connections. Add two resizable panes with separate input focus before considering any broadcast. |
| Move from another client | [Import preview](https://github.com/OthmaneBlial/MobaRust/blob/db32e98/site/media/import.webp) includes folders and per-row decisions | We accept individual SSH addresses. Preview OpenSSH aliases and conflicts before saving. Exclude secrets and never evaluate Match exec. |
| Review terminal output | Prompt navigation, counted search and paste review | Our Linux snapshot can search retained output. Mobile and Windows can extract matching lines with context. Add match counts and keyboard navigation across excerpts. |
| Edit and transfer | [Editor](https://github.com/OthmaneBlial/MobaRust/blob/db32e98/site/media/editor.webp), resume and [remote digest helper](https://github.com/OthmaneBlial/MobaRust/blob/db32e98/crates/mobarust-ssh/src/checksum.rs) with timeout and output limits | Linux handles directory transfers. Add an interruptible job queue, conflict checks, optional verification and read-only previews before write-back. |
| Follow a shell's location | [Directory tracking](https://github.com/OthmaneBlial/MobaRust/blob/db32e98/crates/mobarust-ssh/src/terminal_folder.rs) includes a process-based fallback | Our SFTP tab starts in a saved directory. Offer explicit navigation to a validated shell-reported path without polling other processes. |
| Manage access | Separate SSH, vault and persistence modules, gateways, tunnels and certificates | Linux supports agent and jump hosts. Android and Windows 2.4 support device-backed password storage and a forget action. Agent and jump profiles remain Linux-only. |

The [roadmap](https://github.com/OthmaneBlial/MobaRust/blob/db32e98/ROADMAP.md) prioritizes signing and real hardware testing and lists desktop audio, a Windows Unix environment, X server and package managers. [Window separation](https://github.com/OthmaneBlial/MobaRust/issues/6), [pasting on KDE](https://github.com/OthmaneBlial/MobaRust/issues/8), [tiling font metrics](https://github.com/OthmaneBlial/MobaRust/issues/10) and [editing endpoints](https://github.com/OthmaneBlial/MobaRust/issues/21) suggest useful regression cases. These reports include closed issues. No upstream code or artwork is included here.

## Other clients

| Reference | Useful pattern | Gap or decision |
| --- | --- | --- |
| [MobaXterm](https://mobaxterm.mobatek.net/features.html) | Side-by-side SSH and SFTP, tunnel manager | Link the shell and file views, then add named forwarding rules. |
| [Termius](https://termius.com/) | Snippets and multi-device workflows | Start with local templates, preview substitutions and require an explicit send. |
| [Tabby](https://github.com/Eugeny/tabby) | Split terminals and customizable shortcuts | Add keyboard pane focus and editable bindings. |
| [WindTerm](https://github.com/kingToolbox/WindTerm) | SSH, tmux and local shells in one client | Add tmux-aware copy guidance and reconnect without replaying input. |
| [Xshell](https://www.netsarang.com/en/xshell/) | Compose pane and quick commands | Let users edit multiline input before pasting. |
| [SecureCRT](https://www.vandyke.com/products/securecrt/) | Organized command manager | Scope templates by profile and show the destination. |
| [Royal TS](https://www.royalapps.com/ts/win/features) | Gateway and task reuse | Support named jump profiles with cycle detection. |
| [Remmina](https://remmina.org/) | Multiple remote desktop protocols | Keep remote desktops optional and separate from shell sessions. |
| [PuTTY](https://www.chiark.greenend.org.uk/~sgtatham/putty/) | Small standalone client tools | Offer a Windows ZIP and document its runtime needs. |
| [WinSCP](https://winscp.net/eng/docs/feature_index) | Background transfers, editor and synchronization | Queue jobs independently of browsing and preview destructive changes. |
| [FileZilla](https://filezilla-project.org/client_features.php) | Resume, comparison and filename filters | Filter the current remote folder now, then add comparison by size and time. |
| [RustDesk](https://rustdesk.com/) | Self-hosted desktop access | Remote screen sharing has separate trust and deployment requirements. Defer it. |
| [Termix](https://github.com/Termix-SSH/Termix) | Self-hosted management and plugins | Explore an opt-in health view over an existing authenticated session. |

## Delivery order

1. **Reliability.** Test Android rotation, keyboard, reconnect and SFTP against a disposable server. Cover Windows DPI and clipboard, Linux Wayland and X11, mixed RTL text, CJK width and Bengali input. Add translated interface strings with system locale and a manual override.
2. **Connection parity.** Add secure device storage and agent support where available, jump profiles and a reviewed import. Keep unknown-host confirmation and changed-key rejection covered by tests.
3. **Files.** Add cancelable recursive mobile transfers, a bounded queue, retries and safe resumption. Test disconnects, disk full, symlinks and overwrite refusal.
4. **Workspaces.** Split views, session layouts without credentials, snippets, a command palette and read-only CPU, memory, disk and uptime panels. Keep logging off by default.
5. **Distribution.** Test the ZIP in isolation. Evaluate Flatpak sandbox access to the agent and keyring, AUR and winget manifests with versioned checksums, and MSI signing. Snap needs confinement testing. ARM64 needs its own runtime and native runner. macOS needs a port, signing and notarization before DMG or Homebrew distribution.

For discoverability, keep the first connection and the difficult tmux copy case reproducible from the README. Use sanitized sample sessions for demos. Track downloads and reproducible reports by version. Star counts alone cannot tell us which workflows work.
