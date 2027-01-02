from __future__ import annotations

from typing import Callable

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import GObject, Gtk

from .models import ConnectionProfile
from .sftp_browser import SFTPBrowserWidget
from .ssh_console import SSHConsoleWidget


def confirm_production(widget, action):
    dialog = Gtk.MessageDialog(transient_for=widget.get_toplevel(), modal=True,
                               text="Production server", message_type=Gtk.MessageType.WARNING)
    dialog.format_secondary_text(action)
    dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
    dialog.add_button("Continue", Gtk.ResponseType.OK)
    try:
        return dialog.run() == Gtk.ResponseType.OK
    finally:
        dialog.destroy()


class SessionTabs(Gtk.Box):
    """A notebook of independent SSH or SFTP connections."""

    __gsignals__ = {
        "new-tab-requested": (GObject.SignalFlags.RUN_FIRST, None, ()),
        "status-changed": (GObject.SignalFlags.RUN_FIRST, None, (str,)),
    }

    def __init__(self, kind: str, factory: Callable[[], Gtk.Widget], connect_method: str) -> None:
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.kind = kind
        self.factory = factory
        self.connect_method = connect_method
        self.profile: ConnectionProfile | None = None
        self.password = ""
        self.theme = "vscode-dark"
        self.sessions: list[Gtk.Widget] = []

        toolbar = Gtk.Box(spacing=8)
        toolbar.get_style_context().add_class("session-strip")
        self.pack_start(toolbar, False, False, 0)
        new_button = Gtk.Button(label=f"+ New {kind} Tab")
        new_button.get_style_context().add_class("suggested-action")
        new_button.connect("clicked", lambda *_: self.emit("new-tab-requested"))
        toolbar.pack_start(new_button, False, False, 0)
        self.duplicate = Gtk.Button(label="Duplicate tab")
        self.duplicate.set_tooltip_text("Open another connection to the active tab’s server")
        self.duplicate.set_sensitive(False)
        self.duplicate.connect("clicked", self._duplicate_tab)
        toolbar.pack_start(self.duplicate, False, False, 0)
        if kind == "SSH":
            for label, action in (("Group paste", self._compose), ("Compare screens", self._compare), ("Tunnel", self._tunnel)):
                button = Gtk.Button(label=label)
                button.connect("clicked", action)
                toolbar.pack_start(button, False, False, 0)
        self.notebook = Gtk.Notebook()
        self.notebook.set_scrollable(True)
        self.notebook.set_show_border(False)
        self.pack_start(self.notebook, True, True, 0)

        self.empty = Gtk.Label(label=f"Select a saved server, then open a new {kind} tab.")
        self.empty.get_style_context().add_class("empty-state")
        self.pack_start(self.empty, True, True, 0)
        self.notebook.hide()

    def set_profile(self, profile: ConnectionProfile | None, password: str) -> None:
        self.profile = profile
        self.password = password

    def set_theme(self, theme: str) -> None:
        self.theme = theme
        if self.kind == "SSH":
            for session in self.sessions:
                session.set_theme(theme)

    def open_session(self, connect: bool = True) -> Gtk.Widget | None:
        return self._open_profile(self.profile, self.password, connect)

    def _duplicate_tab(self, _button) -> None:
        page = self.notebook.get_current_page()
        if page >= 0:
            active = self.notebook.get_nth_page(page)
            if getattr(active, "forwarding", None):
                self.emit("status-changed", "Use Tunnel to select another port.")
                return
            self._open_profile(active.profile, active.password, True)

    def _open_profile(self, source: ConnectionProfile | None, password: str, connect: bool):
        if source is None:
            self.emit("status-changed", "Select a server first.")
            return None
        errors = source.validate()
        if errors:
            self.emit("status-changed", errors[0])
            return None

        # A session gets a snapshot so later profile edits cannot retarget it.
        profile = ConnectionProfile.from_dict(source.to_dict())
        try:
            session = self.factory()
        except Exception as error:
            self.emit("status-changed", f"Could not open {self.kind} tab: {error}")
            return None
        session.set_profile(profile, password)
        if self.kind == "SSH":
            session.set_theme(self.theme)
        session.connect("status-changed", lambda _widget, message: self.emit("status-changed", message))
        self.sessions.append(session)
        self.duplicate.set_sensitive(True)

        tab = Gtk.Box(spacing=5)
        label = Gtk.Label(label=("PROD · " if profile.production else "") + (profile.name or profile.target))
        tab.pack_start(label, False, False, 0)
        close = Gtk.Button.new_from_icon_name("window-close-symbolic", Gtk.IconSize.MENU)
        close.set_relief(Gtk.ReliefStyle.NONE)
        close.set_tooltip_text(f"Close {self.kind} tab")
        close.connect("clicked", lambda *_: self.close_session(session))
        pin = Gtk.ToggleButton(label="☆")
        pin.set_tooltip_text("Pin tab to prevent accidental closure")
        def toggle_pin(button):
            pinned = button.get_active()
            button.set_label("★" if pinned else "☆")
            close.set_sensitive(not pinned)
            if pinned:
                self.notebook.reorder_child(session, 0)
        pin.connect("toggled", toggle_pin)
        tab.pack_start(pin, False, False, 0)
        tab.pack_start(close, False, False, 0)
        tab.show_all()

        page = self.notebook.append_page(session, tab)
        self.notebook.set_tab_reorderable(session, True)
        self.empty.hide()
        self.notebook.show_all()
        self.notebook.set_current_page(page)
        if connect:
            getattr(session, self.connect_method)()
        return session

    def _tunnel(self, _button):
        from .system_ssh import forwarding_args

        if not self.profile or self.profile.validate():
            self.emit("status-changed", "Save a valid SSH server first.")
            return
        dialog = Gtk.Dialog(title=f"Tunnel via {self.profile.target}", transient_for=self.get_toplevel(), modal=True)
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        dialog.add_button("Start tunnel", Gtk.ResponseType.OK)
        area = dialog.get_content_area()
        area.set_spacing(6)
        area.set_border_width(12)
        mode = Gtk.ComboBoxText()
        for key, label in (("L", "Local"), ("R", "Remote"), ("D", "Dynamic SOCKS5")):
            mode.append(key, label)
        mode.set_active(0)
        area.add(mode)
        listen = Gtk.SpinButton.new_with_range(1, 65535, 1)
        listen.set_value(8080)
        host = Gtk.Entry(text="localhost")
        port = Gtk.SpinButton.new_with_range(1, 65535, 1)
        port.set_value(80)
        for label, field in (("Listen port (127.0.0.1)", listen), ("Destination host", host), ("Destination port", port)):
            area.add(Gtk.Label(label=label))
            area.add(field)
        area.add(Gtk.Label(label="Uses explicit profile settings without SSH config.\nRemote binding depends on server policy. Close tab to stop."))
        mode.connect("changed", lambda m: [w.set_sensitive(m.get_active_id() != "D") for w in (host, port)])
        dialog.show_all()
        try:
            if dialog.run() != Gtk.ResponseType.OK:
                return
            args = forwarding_args(mode.get_active_id(), listen.get_value_as_int(),
                                   host.get_text(), port.get_value_as_int())
        except ValueError as error:
            self.emit("status-changed", str(error))
            return
        finally:
            dialog.destroy()
        profile = ConnectionProfile.from_dict(self.profile.to_dict())
        profile.name = f"{args[-2]} {args[-1]} · {profile.name}"
        tab = self._open_profile(profile, self.password, False)
        if tab:
            tab.forwarding = args
            tab.connect_ssh()

    def _compose(self, _button):
        dialog = Gtk.Dialog(title="Paste into selected SSH tabs", transient_for=self.get_toplevel(), modal=True)
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        dialog.add_button("Review", Gtk.ResponseType.OK)
        area = dialog.get_content_area()
        area.set_border_width(12)
        area.set_spacing(8)
        entry = Gtk.Entry(placeholder_text="Single line, without Enter", width_chars=54)
        area.add(entry)
        checks = []
        for tab in self.sessions:
            if tab.child_pid is None or tab.forwarding:
                continue
            p = tab.profile
            check = Gtk.CheckButton(label=f"{p.name} · {p.target}:{p.port} · {p.tags}")
            area.add(check)
            checks.append((check, tab, tab.child_pid))
        dialog.show_all()
        try:
            if dialog.run() != Gtk.ResponseType.OK:
                return
            line = entry.get_text()
            targets = [(tab, pid) for check, tab, pid in checks if check.get_active()]
        finally:
            dialog.destroy()
        if not targets or not line.strip() or not line.isprintable():
            self.emit("status-changed", "Select connected tabs and enter one printable line.")
            return
        names = [f"{t.profile.name} · {t.profile.target}:{t.profile.port} · {t.profile.tags}" for t, _ in targets]
        review = Gtk.MessageDialog(transient_for=self.get_toplevel(), modal=True,
                                   text="Paste into these terminals?", message_type=Gtk.MessageType.WARNING)
        review.format_secondary_text("\n".join(names) + "\n\n" + line +
                                     "\n\nNo Enter is sent. Check each terminal is at a shell prompt.")
        review.add_button("Cancel", Gtk.ResponseType.CANCEL)
        review.add_button("Paste", Gtk.ResponseType.OK)
        try:
            if review.run() != Gtk.ResponseType.OK:
                return
        finally:
            review.destroy()
        if any(tab not in self.sessions or tab.child_pid != pid for tab, pid in targets):
            self.emit("status-changed", "A session changed. Paste cancelled.")
            return
        for tab, _ in targets:
            tab.terminal.paste_text(line)

    def _compare(self, _button):
        from .reader import visible_text
        groups = {}
        for tab in self.sessions:
            screen = visible_text(tab.terminal)
            p = tab.profile
            groups.setdefault(screen, []).append(f"{p.name} ({p.target}:{p.port})")
        dialog = Gtk.Dialog(title="Compare visible terminal screens", transient_for=self.get_toplevel(), modal=True)
        dialog.set_default_size(850, 580)
        dialog.add_button("Close", Gtk.ResponseType.CLOSE)
        view = Gtk.TextView(editable=False, monospace=True)
        view.get_buffer().set_text("\n\n".join(
            f"── {len(names)} × {', '.join(names)} ──\n{screen}" for screen, names in groups.items()))
        scroll = Gtk.ScrolledWindow()
        scroll.add(view)
        dialog.get_content_area().pack_start(scroll, True, True, 0)
        dialog.show_all()
        dialog.run()
        dialog.destroy()

    def close_session(self, session: Gtk.Widget) -> None:
        if session not in self.sessions:
            return
        if session.profile.production and not confirm_production(self, f"Close {session.profile.target}?"):
            return
        session.shutdown()
        page = self.notebook.page_num(session)
        if page >= 0:
            self.notebook.remove_page(page)
        self.sessions.remove(session)
        if not self.sessions:
            self.duplicate.set_sensitive(False)
            self.notebook.hide()
            self.empty.show()
        self.emit("status-changed", f"Closed {self.kind} tab.")

    def shutdown(self) -> None:
        for session in list(self.sessions):
            session.shutdown()


class SSHSessionTabs(SessionTabs):
    def __init__(self) -> None:
        super().__init__("SSH", SSHConsoleWidget, "connect_ssh")


class SFTPSessionTabs(SessionTabs):
    def __init__(self) -> None:
        super().__init__("SFTP", SFTPBrowserWidget, "connect_sftp")
