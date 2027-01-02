"""Opt-in, read-only Linux resource monitoring over dedicated SSH connections."""
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from datetime import datetime
import math
import time

from gi.repository import GLib, Gtk
from .models import ConnectionProfile, filter_profiles
from .secrets import PasswordStoreError
from .sftp import SFTPService, UnknownHostKeyError

PROBE = r"""
LC_ALL=C; export LC_ALL
awk '/^cpu /{printf "%.0f %.0f\n",$2+$3+$4+$5+$6+$7+$8+$9,$5+$6; exit}' /proc/stat
sleep 1
awk '/^cpu /{printf "%.0f %.0f\n",$2+$3+$4+$5+$6+$7+$8+$9,$5+$6; exit}' /proc/stat
awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{if(t && a!="")print int(100*(t-a)/t)}' /proc/meminfo
df -Pk / | awk 'NR==2 {sub(/%/,"",$5);print $5}'
awk '{print int($1)}' /proc/uptime
awk '{print $1}' /proc/loadavg
"""


@dataclass(frozen=True)
class Sample:
    cpu: int
    memory: int
    disk: int
    uptime: int
    load: float

    @classmethod
    def parse(cls, raw):
        fields = raw.split()
        if len(fields) != 8:
            raise ValueError("Expected Linux /proc and df output.")
        start, idle, end, idle_end, memory, disk, uptime = map(int, fields[:7])
        load = float(fields[7])
        elapsed, rest = end - start, idle_end - idle
        if not (elapsed > 0 and 0 <= rest <= elapsed and 0 <= memory <= 100 and
                0 <= disk <= 100 and uptime >= 0 and math.isfinite(load) and load >= 0):
            raise ValueError("Invalid Linux resource counters.")
        return cls(round(100 * (elapsed - rest) / elapsed), memory, disk, uptime, load)


def sample(service):
    if not service.ssh or not service.ssh.get_transport().is_active():
        service.connect(ssh_only=True)
    _, stdout, _stderr = service.ssh.exec_command(PROBE, timeout=10)
    channel = stdout.channel
    try:
        deadline = time.monotonic() + 12
        data = bytearray()
        while True:
            left = deadline - time.monotonic()
            if left <= 0:
                raise TimeoutError("Monitoring timed out.")
            channel.settimeout(left)
            chunk = channel.recv(1024)
            if not chunk:
                return Sample.parse(data.decode("ascii"))
            data.extend(chunk)
            if len(data) > 1024:
                raise ValueError("Unexpected monitoring output.")
    finally:
        channel.close()


def label(text, style=None):
    widget = Gtk.Label(label=text, xalign=0)
    if style:
        widget.get_style_context().add_class(style)
    return widget


class Monitor(Gtk.Box):
    def __init__(self, window):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        self.window = window
        self.pool = ThreadPoolExecutor(max_workers=4)
        self.rows = {}
        self.busy = set()
        self.failed = set()
        self.timer = None
        self.set_border_width(20)
        tools = Gtk.Box(spacing=8)
        self.pack_start(tools, False, False, 0)
        tools.pack_start(label("Server health", "server-title"), True, True, 0)
        self.auto = Gtk.CheckButton(label="Every 15 seconds")
        self.auto.connect("toggled", self._toggle)
        tools.add(self.auto)
        for title, callback in (("Select servers", self.choose), ("Refresh", self.refresh), ("Stop", self.stop)):
            button = Gtk.Button(label=title)
            if title == "Select servers":
                button.get_style_context().add_class("suggested-action")
            button.connect("clicked", callback)
            tools.add(button)
        self.summary = label("")
        self.pack_start(self.summary, False, False, 0)
        self.grid = Gtk.Grid(column_spacing=24, row_spacing=20)
        self.grid.set_border_width(14)
        scroll = Gtk.ScrolledWindow()
        scroll.add(self.grid)
        self.pack_start(scroll, True, True, 0)
        self.pack_start(label("Linux  ·  CPU sampled over 1 second  ·  Root filesystem  ·  Warning at 90%", "muted-light"),
                        False, False, 0)
        self.draw_rows()
        self.connect("destroy", self.shutdown)

    def choose(self, _button):
        w = self.window
        matches = filter_profiles(w.profiles, w.search_entry.get_text())
        selected = w._choose_profiles([p for p in matches if not p.validate()], "Monitor Linux servers")
        if not selected:
            return
        self.clear()
        for p in selected:
            password = ""
            if p.id == w.current_profile_id and p == w.ssh_sessions.profile:
                password = w.ssh_sessions.password
            elif p.save_password:
                try:
                    password = w.password_store.load(p.id)
                except PasswordStoreError:
                    pass
            service = SFTPService(ConnectionProfile.from_dict(p.to_dict()), password)
            self.rows[service] = ("Waiting", None)
        self.refresh()

    def _toggle(self, button):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = None
        if button.get_active():
            self.timer = GLib.timeout_add_seconds(15, self.refresh, None)

    def refresh(self, button=True):
        if button is not None:
            self.failed.clear()
        for service in self.rows:
            if service in self.busy or service in self.failed:
                continue
            self.busy.add(service)
            future = self.pool.submit(sample, service)
            future.add_done_callback(lambda f, s=service: GLib.idle_add(self.finish, s, f))
        self.draw_rows()
        return True

    def finish(self, service, future):
        self.busy.discard(service)
        if service not in self.rows:
            service.close()
            return False
        try:
            result = future.result()
            self.rows[service] = (datetime.now().strftime("%H:%M:%S"), result)
        except Exception as error:
            service.close()
            self.failed.add(service)
            message = ("Verify the host key in SFTP first." if isinstance(error, UnknownHostKeyError)
                       else str(error) or "No response")
            self.rows[service] = (message, None)
        self.draw_rows()
        return False

    def clear(self):
        for service in self.rows:
            if service not in self.busy:
                service.close()
        self.rows.clear()
        self.failed.clear()

    def stop(self, *_args):
        self.auto.set_active(False)
        self.clear()
        self.draw_rows()

    def shutdown(self, *_args):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = None
        self.clear()
        self.pool.shutdown(wait=False, cancel_futures=True)

    def draw_rows(self):
        for child in self.grid.get_children():
            self.grid.remove(child)
        if not self.rows:
            self.summary.set_text("Select saved servers to read Linux metrics over SSH. Stop closes monitoring connections.")
            return
        for col, title in enumerate(("SERVER", "CPU", "MEMORY", "DISK  /", "LOAD  1m", "UPTIME", "UPDATED")):
            self.grid.attach(label(title, "eyebrow"), col, 0, 1, 1)
        warnings = 0
        for row, (service, (status, reading)) in enumerate(self.rows.items(), 1):
            p = service.profile
            name = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            name.add(label(p.name))
            name.add(label(p.host, "muted-light"))
            self.grid.attach(name, 0, row, 1, 1)
            if not reading:
                msg = label("Connecting…" if service in self.busy else status)
                msg.set_line_wrap(True)
                msg.set_max_width_chars(56)
                self.grid.attach(msg, 1, row, 6, 1)
                continue
            usage = (reading.cpu, reading.memory, reading.disk)
            warnings += int(max(usage) >= 90)
            for col, value in enumerate(usage, 1):
                cell = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
                cell.add(label(f"{value}%" + ("  ⚠" if value >= 90 else "")))
                bar = Gtk.ProgressBar(fraction=value / 100)
                bar.set_hexpand(True)
                bar.get_style_context().add_class("metric-warning" if value >= 90 else "metric")
                cell.add(bar)
                self.grid.attach(cell, col, row, 1, 1)
            self.grid.attach(label(f"{reading.load:.2f}"), 4, row, 1, 1)
            minutes = reading.uptime // 60
            self.grid.attach(label(f"{minutes // 1440}d {minutes // 60 % 24}h {minutes % 60}m"), 5, row, 1, 1)
            self.grid.attach(label("Updating…" if service in self.busy else status, "muted-light"), 6, row, 1, 1)
        self.summary.set_text(f"{len(self.rows)} selected   ·   {sum(bool(r) for _, r in self.rows.values())} reporting   ·   "
                              f"{warnings} at or above threshold" + ("   ·   Refresh to retry failures" if self.failed else ""))
        self.grid.show_all()
