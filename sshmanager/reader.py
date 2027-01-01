"""A local, selectable snapshot for mouse-driven full-screen terminals."""

from gi.repository import Gdk, Gtk, Vte


def visible_text(terminal: Vte.Terminal) -> str:
    if hasattr(terminal, "get_text_format"):
        text = terminal.get_text_format(Vte.Format.TEXT)
    else:
        text, _attributes = terminal.get_text(None, None)
    return (text or "").rstrip("\n")


def show_reader(terminal: Vte.Terminal, status) -> None:
    text = visible_text(terminal)
    if not text.strip():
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

    def copy(_button, all_text):
        bounds = buffer.get_bounds() if all_text else buffer.get_selection_bounds()
        if not bounds:
            hint.set_text("Select the words you want to copy first.")
            return
        value = buffer.get_text(*bounds, False)
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(value, -1)
        hint.set_text("Copied to your desktop clipboard.")
        status("Copied terminal text.")

    for label, everything in (("Copy selection", False), ("Copy screen", True)):
        button = Gtk.Button(label=label)
        button.connect("clicked", copy, everything)
        dialog.get_action_area().pack_start(button, False, False, 0)
    dialog.show_all()
    try:
        dialog.run()
    finally:
        dialog.destroy()
        terminal.grab_focus()
