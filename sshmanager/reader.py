"""A local, selectable snapshot for mouse-driven full-screen terminals."""

from gi.repository import Gdk, Gtk, Vte


def visible_text(terminal: Vte.Terminal) -> str:
    if hasattr(terminal, "get_text_format"):
        text = terminal.get_text_format(Vte.Format.TEXT)
    else:
        text, _attributes = terminal.get_text(None, None)
    return (text or "").rstrip("\n")


def history_text(terminal: Vte.Terminal) -> str:
    """VTE uses absolute rows even after scrollback starts dropping lines."""
    _, cursor = terminal.get_cursor_position()
    rows = terminal.get_row_count()
    retained = int(terminal.get_vadjustment().get_upper())
    bounds = (max(0, cursor - retained), 0, cursor + rows, terminal.get_column_count())
    if hasattr(terminal, "get_text_range_format"):
        text, _ = terminal.get_text_range_format(Vte.Format.TEXT, *bounds)
    else:
        text, _ = terminal.get_text_range(*bounds, None, None)
    return (text or "").strip("\n")


def show_reader(terminal: Vte.Terminal, status) -> None:
    text = visible_text(terminal)
    if not text.strip() and not history_text(terminal).strip():
        status("No visible text. Hold Shift while dragging to select in tmux.")
        return
    dialog = Gtk.Dialog(title="Read & copy", transient_for=terminal.get_toplevel(),
                        modal=True, destroy_with_parent=True)
    dialog.set_default_size(820, 530)
    dialog.add_button("Close", Gtk.ResponseType.CLOSE)
    area = dialog.get_content_area()
    area.set_border_width(16)
    area.set_spacing(12)
    hint = Gtk.Label(label="Screen snapshot  ·  Select text here or hold Shift and drag in the live terminal.")
    hint.set_xalign(0)
    hint.set_line_wrap(True)
    area.pack_start(hint, False, False, 0)
    controls = Gtk.Box(spacing=8)
    history = Gtk.CheckButton(label="Include scrollback")
    query = Gtk.SearchEntry()
    query.set_placeholder_text("Find in snapshot")
    controls.pack_start(history, False, False, 0)
    controls.pack_start(query, True, True, 0)
    area.pack_start(controls, False, False, 0)
    scroll = Gtk.ScrolledWindow()
    area.pack_start(scroll, True, True, 0)
    view = Gtk.TextView()
    view.set_editable(False)
    view.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
    view.set_left_margin(16)
    view.set_right_margin(16)
    view.set_top_margin(12)
    view.set_bottom_margin(12)
    view.set_pixels_below_lines(4)
    view.get_style_context().add_class("screen-reader")
    scroll.add(view)
    buffer = view.get_buffer()
    buffer.set_text(text)
    buffer.place_cursor(buffer.get_start_iter())

    def find(_widget, reverse=False, restart=False):
        needle = query.get_text()
        start, end = buffer.get_bounds()
        selection = buffer.get_selection_bounds()
        if not needle:
            buffer.place_cursor(start)
            hint.set_text("Select text to copy.")
            return
        edge = end if reverse else start
        origin = edge if restart or not selection else selection[0 if reverse else 1]
        flags = Gtk.TextSearchFlags.CASE_INSENSITIVE | Gtk.TextSearchFlags.TEXT_ONLY
        search = Gtk.TextIter.backward_search if reverse else Gtk.TextIter.forward_search
        match = search(origin, needle, flags, None) or search(edge, needle, flags, None)
        if not match:
            buffer.place_cursor(start)
            hint.set_text("No matches in this snapshot.")
            return
        buffer.select_range(*match)
        view.scroll_to_mark(buffer.get_insert(), 0.15, True, 0, 0.5)
        hint.set_text("Match selected. Press Enter for the next result.")

    def switch_scope(toggle):
        expanded = toggle.get_active()
        buffer.set_text(history_text(terminal) if expanded else text)
        buffer.place_cursor(buffer.get_start_iter())
        if query.get_text():
            find(query, restart=True)
        else:
            hint.set_text("Local scrollback may contain secrets. Review before copying."
                          if expanded else "Screen snapshot")
            view.scroll_to_mark(buffer.get_insert(), 0, True, 0, 0)

    history.connect("toggled", switch_scope)
    query.connect("search-changed", find, False, True)
    query.connect("activate", find)
    for name, reverse in (("Previous", True), ("Next", False)):
        button = Gtk.Button(label=name)
        button.connect("clicked", find, reverse)
        controls.pack_start(button, False, False, 0)
    if not text.strip():
        history.set_active(True)

    def copy(_button, all_text):
        bounds = buffer.get_bounds() if all_text else buffer.get_selection_bounds()
        if not bounds:
            hint.set_text("Select the words you want to copy first.")
            return
        value = buffer.get_text(*bounds, False)
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(value, -1)
        hint.set_text("Copied to your desktop clipboard.")
        status("Copied terminal text.")

    for label, everything in (("Copy selection", False), ("Copy snapshot", True)):
        button = Gtk.Button(label=label)
        button.connect("clicked", copy, everything)
        dialog.get_action_area().pack_start(button, False, False, 0)
    dialog.show_all()
    try:
        dialog.run()
    finally:
        dialog.destroy()
        terminal.grab_focus()
