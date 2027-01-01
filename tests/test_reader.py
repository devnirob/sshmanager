import unittest
from unittest.mock import Mock, patch

from sshmanager.ssh_console import SSHConsoleWidget, Vte, paste_preview
from sshmanager.reader import history_text, visible_text


class ReaderTests(unittest.TestCase):
    def test_review_paste(self):
        self.assertIsNone(paste_preview("বাংলা שלום 中文 🙂"))
        self.assertEqual(paste_preview("line\n"), "line\n")
        self.assertEqual(paste_preview("\x1b\r\t\u202e"), r"\x1b\r\t\u202e")

    def test_history_after_rollover(self):
        terminal = Mock()
        terminal.get_cursor_position.return_value = (4, 25000)
        terminal.get_vadjustment.return_value.get_upper.return_value = 20000
        terminal.get_row_count.return_value = 24
        terminal.get_column_count.return_value = 80
        terminal.get_text_range_format.return_value = ("\n  বাংলা\nשלום\n", 20)
        self.assertEqual(history_text(terminal), "  বাংলা\nשלום")
        terminal.get_text_range_format.assert_called_once_with(
            Vte.Format.TEXT, 5000, 0, 25024, 80
        )

    def test_unicode_snapshot_preserves_indent(self):
        terminal = Mock()
        terminal.get_text_format.return_value = "  বাংলা ভাষা • العربية • हिन्दी\n\n"
        self.assertEqual(visible_text(terminal), "  বাংলা ভাষা • العربية • हिन्दी")

    def test_compatibility_with_older_vte(self):
        terminal = Mock(spec=["get_text"])
        terminal.get_text.return_value = ("Text\n", [])
        self.assertEqual(visible_text(terminal), "Text")

    @patch("sshmanager.ssh_console.show_reader")
    def test_copy_fallback_when_mouse_captured(self, reader):
        console = Mock()
        console.terminal.get_has_selection.return_value = False
        SSHConsoleWidget.copy_selection(console)
        reader.assert_called_once_with(console.terminal, console._status)
        console.terminal.copy_clipboard_format.assert_not_called()

    @patch("sshmanager.ssh_console.show_reader")
    def test_regular_copy_still_works(self, reader):
        console = Mock()
        console.terminal.get_has_selection.return_value = True
        SSHConsoleWidget.copy_selection(console)
        reader.assert_not_called()
        console.terminal.copy_clipboard_format.assert_called_once_with(Vte.Format.TEXT)
