from __future__ import annotations

import os
import signal
import unicodedata

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("Vte", "2.91")
from gi.repository import Gdk, GLib, GObject, Gtk, Pango, Vte

from .models import ConnectionProfile
from .reader import show_reader
from .system_ssh import ssh_command
from .themes import TERMINAL_THEMES

PASSWORD_CHILD_FD = 9


def _password_fd_setup(source_fd: int):
    """Return the minimal child setup needed to expose the password pipe."""

    def setup(_user_data: object) -> None:
        if source_fd == PASSWORD_CHILD_FD:
            os.set_inheritable(PASSWORD_CHILD_FD, True)
        else:
            os.dup2(source_fd, PASSWORD_CHILD_FD, inheritable=True)

    return setup


def ssh_exit_message(status: int) -> str:
    """Translate VTE's wait status into an actionable, human-readable result."""
    try:
        exit_code = os.waitstatus_to_exitcode(status)
    except ValueError:
        exit_code = status
    if exit_code == 0:
        return "SSH session ended."
    if exit_code == 5:
        return "SSH authentication failed. Check the saved password and try again."
    if exit_code < 0:
        return f"SSH session was stopped by signal {-exit_code}."
    return f"SSH session ended with exit code {exit_code}."


def paste_preview(text: str) -> str | None:
    """Identify control characters and directional overrides before pasting."""
    if not any(unicodedata.category(c) == "Cc" or
               unicodedata.bidirectional(c) in {"LRE", "RLE", "LRO", "RLO", "PDF", "LRI", "RLI", "FSI", "PDI"}
               for c in text):
        return None
    return "".join(c if c.isprintable() or c == "\n" else ascii(c)[1:-1]
                   for c in text)


class SSHConsoleWidget(Gtk.Box):
    __gsignals__ = {"status-changed": (GObject.SignalFlags.RUN_FIRST, None, (str,))}

    def __init__(self) -> None:
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.profile: ConnectionProfile | None = None
        self.password = ""
        self.forwarding = None
        self.child_pid: int | None = None
        self.theme_name = "vscode-dark"
        self._build_ui()

    def _build_ui(self) -> None:
        toolbar = self.toolbar = Gtk.Box(spacing=6)
        toolbar.get_style_context().add_class("tool-strip")
        self.pack_start(toolbar, False, False, 0)

        self.connect_button = Gtk.Button(label="Connect")
        self.connect_button.get_style_context().add_class("suggested-action")
        self.connect_button.connect("clicked", lambda *_: self.connect_ssh())
        toolbar.pack_start(self.connect_button, False, False, 0)

        self.disconnect_button = Gtk.Button(label="Disconnect")
        self.disconnect_button.set_sensitive(False)
        self.disconnect_button.connect("clicked", lambda *_: self.request_disconnect())
        toolbar.pack_start(self.disconnect_button, False, False, 0)

        copy_button = Gtk.Button(label="Copy")
        copy_button.set_tooltip_text("Copy selection or open a readable snapshot (Ctrl+Shift+C)")
        copy_button.connect("clicked", lambda *_: self.copy_selection())
        toolbar.pack_start(copy_button, False, False, 0)

        reader = Gtk.Button(label="Read & copy")
        reader.set_tooltip_text("Search and copy terminal output (Ctrl+Shift+R)")
        reader.connect("clicked", lambda _: show_reader(self.terminal, self._status))
        toolbar.pack_start(reader, False, False, 0)

        paste_button = Gtk.Button(label="Paste")
        paste_button.set_tooltip_text("Paste clipboard text (Ctrl+Shift+V)")
        paste_button.connect("clicked", lambda *_: self.paste_clipboard())
        toolbar.pack_start(paste_button, False, False, 0)

        clear_button = Gtk.Button(label="Clear")
        clear_button.connect("clicked", lambda *_: self.terminal.reset(True, True))
        toolbar.pack_start(clear_button, False, False, 0)

        native_button = Gtk.Button.new_from_icon_name("window-new-symbolic", Gtk.IconSize.BUTTON)
        native_button.set_tooltip_text("Open a new connection in a separate window")
        native_button.connect("clicked", lambda *_: self.open_native_terminal())
        toolbar.pack_end(native_button, False, False, 0)

        self.base_font = Pango.FontDescription("Monospace 11")
        self.font_size = 11
        font = Gtk.Button.new_from_icon_name("preferences-desktop-font-symbolic", Gtk.IconSize.BUTTON)
        font.set_tooltip_text("Choose a fixed-width font for this tab")
        font.connect("clicked", self._choose_font)
        toolbar.pack_start(font, False, False, 0)
        for label, delta in (("−", -1), ("100%", 0), ("+", 1)):
            button = Gtk.Button(label=label)
            button.set_tooltip_text("Reset text size" if not delta else "Change terminal text size")
            button.connect("clicked", lambda _, step=delta: self._zoom(step))
            toolbar.pack_start(button, False, False, 0)
        find = Gtk.Button(label="Find")
        find.set_tooltip_text("Find in terminal (Ctrl+Shift+F)")
        find.connect("clicked", lambda _: self._show_find())
        toolbar.pack_start(find, False, False, 0)
        self.find_bar = Gtk.Box(spacing=6)
        self.find_bar.set_no_show_all(True)
        self.pack_start(self.find_bar, False, False, 0)
        self.regex_mode = Gtk.CheckButton(label="Regex")
        self.find_bar.pack_start(self.regex_mode, False, False, 0)
        self.query = Gtk.SearchEntry()
        self.query.set_placeholder_text("Find text in this tab")
        self.query.connect("activate", lambda _: self._find(False))
        self.query.connect("stop-search", lambda _: self._hide_find())
        self.find_bar.pack_start(self.query, True, True, 0)
        for label, callback in (("Previous", lambda _: self._find(True)),
                                ("Next", lambda _: self._find(False)),
                                ("Close", lambda _: self._hide_find())):
            button = Gtk.Button(label=label)
            button.connect("clicked", callback)
            self.find_bar.pack_start(button, False, False, 0)
        for child in self.find_bar.get_children():
            child.show()
        self.last_query = ""
        self.terminal = Vte.Terminal()
        self.terminal.search_set_wrap_around(True)
        self.terminal.set_hexpand(True)
        self.terminal.set_vexpand(True)
        self.terminal.set_scrollback_lines(20000)
        self.terminal.set_scroll_on_output(False)
        self.terminal.set_scroll_on_keystroke(True)
        self.terminal.set_mouse_autohide(True)
        self.terminal.set_font(self.base_font)
        self.terminal.set_enable_bidi(True)
        self.terminal.set_enable_shaping(True)
        self.terminal.connect("child-exited", self._on_child_exited)
        self.terminal.connect("key-press-event", self._on_terminal_key_press)
        pane = Gtk.Box()
        pane.pack_start(self.terminal, True, True, 0)
        pane.pack_end(Gtk.Scrollbar(orientation=Gtk.Orientation.VERTICAL,
                                    adjustment=self.terminal.get_vadjustment()), False, False, 0)
        self.pack_start(pane, True, True, 0)

        self._write_banner("Choose a saved server and press Connect.")

    def _choose_font(self, _button):
        dialog = Gtk.FontChooserDialog(title="Terminal font", transient_for=self.get_toplevel())
        dialog.set_filter_func(lambda family, face, data: family.is_monospace(), None)
        dialog.set_font_desc(self.base_font)
        try:
            if dialog.run() == Gtk.ResponseType.OK:
                selected = dialog.get_font_desc()
                if selected:
                    self.base_font = selected
                    self._zoom(0)
        finally:
            dialog.destroy()

    def _zoom(self, delta: int) -> None:
        size = self.font_size + delta if delta else self.base_font.get_size() / Pango.SCALE
        self.font_size = max(7, min(32, size))
        font = self.base_font.copy()
        font.set_size(round(self.font_size * Pango.SCALE))
        self.terminal.set_font(font)
        self.terminal.grab_focus()

    def _show_find(self) -> None:
        self.find_bar.show()
        self.query.grab_focus()
        self.query.select_region(0, -1)

    def _hide_find(self) -> None:
        self.find_bar.hide()
        self.terminal.grab_focus()

    def _find(self, backwards: bool) -> bool:
        text = self.query.get_text()
        if not text:
            return False
        mode = self.regex_mode.get_active()
        if (text, mode) != self.last_query:
            # VTE uses PCRE2. Quote all metacharacters for a literal search.
            pattern = text if mode else GLib.regex_escape_string(text, -1)
            flags = Vte.REGEX_FLAGS_DEFAULT | 0x400 | 0x8  # MULTILINE, CASELESS
            try:
                regex = Vte.Regex.new_for_search(pattern, -1, flags)
            except GLib.Error as error:
                self._status(f"Invalid pattern: {error.message}")
                return False
            self.terminal.search_set_regex(regex, 0)
            self.last_query = (text, mode)
        found = self.terminal.search_find_previous() if backwards else self.terminal.search_find_next()
        self._status("Match found" if found else "No match in this terminal")
        return found

    def set_theme(self, theme_name: str) -> None:
        self.theme_name = theme_name
        theme = TERMINAL_THEMES.get(theme_name, TERMINAL_THEMES["vscode-dark"])

        def color(value: str) -> Gdk.RGBA:
            rgba = Gdk.RGBA()
            rgba.parse(value)
            return rgba

        foreground = color(theme["foreground"])
        background = color(theme["background"])
        palette = [color(value) for value in theme["palette"]]
        self.terminal.set_colors(foreground, background, palette)
        self.terminal.set_color_cursor(color(theme["cursor"]))
        self.terminal.set_color_highlight(color(theme["highlight"]))

    def copy_selection(self) -> None:
        if self.terminal.get_has_selection():
            self.terminal.copy_clipboard_format(Vte.Format.TEXT)
            self._status("Copied terminal selection.")
        else:
            show_reader(self.terminal, self._status)

    def paste_clipboard(self) -> None:
        value = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).wait_for_text()
        if not value:
            return
        preview = paste_preview(value)
        if self.profile and self.profile.production:
            preview = f"PRODUCTION · {self.profile.target}:{self.profile.port}\n\n{preview or value}"
        if preview is not None:
            dialog = Gtk.Dialog(title="Review terminal paste", transient_for=self.get_toplevel(),
                                modal=True, destroy_with_parent=True)
            dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
            dialog.add_button("Paste", Gtk.ResponseType.OK)
            dialog.set_default_response(Gtk.ResponseType.CANCEL)
            dialog.set_default_size(580, 320)
            area = dialog.get_content_area()
            area.set_border_width(12)
            area.pack_start(Gtk.Label(label="Newlines or control characters may run commands immediately.",
                                       wrap=True), False, False, 8)
            scroll = Gtk.ScrolledWindow()
            view = Gtk.TextView(editable=False, wrap_mode=Gtk.WrapMode.WORD_CHAR)
            view.get_buffer().set_text(preview)
            scroll.add(view)
            area.pack_start(scroll, True, True, 0)
            dialog.show_all()
            try:
                if dialog.run() != Gtk.ResponseType.OK:
                    return
            finally:
                dialog.destroy()
        self.terminal.paste_text(value)

    def _on_terminal_key_press(self, _terminal: Vte.Terminal, event: Gdk.EventKey) -> bool:
        modifiers = event.state & Gtk.accelerator_get_default_mod_mask()
        copy_paste_modifiers = Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.SHIFT_MASK
        if modifiers == Gdk.ModifierType.SHIFT_MASK and event.keyval == Gdk.KEY_Insert:
            self.paste_clipboard()
            return True
        if modifiers != copy_paste_modifiers:
            return False
        key = Gdk.keyval_to_lower(event.keyval)
        if key == Gdk.KEY_r:
            show_reader(self.terminal, self._status)
            return True
        if key == Gdk.KEY_f:
            self._show_find()
            return True
        if key == Gdk.KEY_c:
            self.copy_selection()
            return True
        if key == Gdk.KEY_v:
            self.paste_clipboard()
            return True
        return False

    def set_profile(self, profile: ConnectionProfile | None, password: str) -> None:
        self.profile = profile
        self.password = password

    def connect_ssh(self) -> None:
        if self.child_pid is not None:
            self._status("A terminal session is already open.")
            return
        if self.profile is None:
            self._status("Select a server first.")
            return
        errors = self.profile.validate()
        if errors:
            self._status(errors[0])
            return

        password_fd: int | None = None
        child_setup = None
        if self.password:
            password_fd, password_writer = os.pipe()
            try:
                os.write(password_writer, self.password.encode("utf-8"))
            finally:
                os.close(password_writer)
            child_setup = _password_fd_setup(password_fd)
        command, environment = ssh_command(
            self.profile,
            self.password,
            PASSWORD_CHILD_FD if password_fd is not None else None,
        )
        if self.forwarding:
            index = command.index("ClearAllForwardings=yes")
            del command[index - 1:index + 1]
            command[-1:-1] = self.forwarding
        self.terminal.reset(True, True)
        self._write_banner(f"Connecting to {self.profile.target}:{self.profile.port} ...")
        self.connect_button.set_sensitive(False)
        self.disconnect_button.set_sensitive(True)
        try:
            success, pid = self.terminal.spawn_sync(
                Vte.PtyFlags.DEFAULT,
                str(os.path.expanduser("~")),
                command,
                environment,
                GLib.SpawnFlags.SEARCH_PATH,
                child_setup,
                None,
                None,
            )
        except GLib.Error as error:
            self._write_banner(f"Could not start SSH: {error.message}")
            self._set_disconnected()
            self._status(f"Could not start SSH: {error.message}")
            return
        finally:
            if password_fd is not None:
                os.close(password_fd)
        if not success:
            self._set_disconnected()
            self._status("VTE could not create the SSH process.")
            return
        self.child_pid = pid
        self.terminal.grab_focus()
        self._status(f"Connected terminal for {self.profile.name}.")

    def request_disconnect(self):
        from .session_tabs import confirm_production
        if not self.profile or not self.profile.production or confirm_production(self, "Disconnect SSH?"):
            self.disconnect_ssh()

    def disconnect_ssh(self) -> None:
        if self.child_pid is not None:
            try:
                process_group = os.getpgid(self.child_pid)
                if process_group != os.getpgrp():
                    os.killpg(process_group, signal.SIGHUP)
                else:
                    os.kill(self.child_pid, signal.SIGHUP)
            except ProcessLookupError:
                pass
        self._set_disconnected()
        self._status("SSH session disconnected.")

    def open_native_terminal(self) -> None:
        if self.forwarding:
            self._status("Use Tunnel to select another port.")
            return
        if self.profile is None or self.profile.validate():
            self._status("Save valid server details first.")
            return
        window = Gtk.Window(title=f"{self.profile.name} — SSH Manager")
        window.production = self.profile.production
        window.set_default_size(960, 620)
        parent = self.get_toplevel()
        if isinstance(parent, Gtk.Window):
            window.set_transient_for(parent)
            window.set_destroy_with_parent(True)
        console = SSHConsoleWidget()
        console.set_profile(ConnectionProfile.from_dict(self.profile.to_dict()), self.password)
        console.set_theme(self.theme_name)
        console.connect("status-changed", lambda _widget, message: self._status(message))
        window.add(console)

        def close_window(*_args) -> bool:
            from .session_tabs import confirm_production
            if window.production and not confirm_production(window, "Close terminal?"):
                return True
            console.shutdown()
            return False

        window.connect("delete-event", close_window)
        window.show_all()
        console.connect_ssh()
        self._status(f"Opened a separate SSH window for {self.profile.name}.")

    def shutdown(self) -> None:
        self.disconnect_ssh()

    def _on_child_exited(self, _terminal: Vte.Terminal, status: int) -> None:
        self._set_disconnected()
        self._status(ssh_exit_message(status))

    def _set_disconnected(self) -> None:
        self.child_pid = None
        self.connect_button.set_sensitive(True)
        self.disconnect_button.set_sensitive(False)

    def _write_banner(self, message: str) -> None:
        self.terminal.feed(f"\r\n\x1b[1;38;5;81mSSH Manager\x1b[0m  {message}\r\n\r\n".encode())

    def _status(self, message: str) -> None:
        self.emit("status-changed", message)
