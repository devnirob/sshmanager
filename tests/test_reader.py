import unittest
from unittest.mock import Mock, patch

from sshmanager.ssh_console import SSHConsoleWidget, Vte
from sshmanager.reader import visible_text


class ReaderTests(unittest.TestCase):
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
