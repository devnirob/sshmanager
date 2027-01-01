import unittest
from unittest.mock import Mock

from sshmanager.models import ConnectionProfile
from sshmanager.secrets import PasswordStoreError
from sshmanager.ui import MainWindow


class KeyringTests(unittest.TestCase):
    def setUp(self):
        window = self.window = Mock()
        profile = ConnectionProfile.create()
        window.current_profile.return_value = profile
        window.profiles = [profile]
        for field, value in zip(
            ("name", "host", "port", "username", "remote", "key", "jump", "password"),
            ("Test", "example.org", "22", "user", "/", "", "", "temporary"),
        ):
            getattr(window, field + "_entry").get_text.return_value = value
        window.notes.get_buffer.return_value.get_text.return_value = ""
        window.use_agent.get_active.return_value = False
        window.save_password.get_active.return_value = True

    def test_unavailable_keyring(self):
        window = self.window
        window.password_store.save.side_effect = PasswordStoreError("unavailable")
        self.assertTrue(MainWindow._save_form(window))
        saved = window.profile_store.save.call_args.args[0][0]
        self.assertFalse(saved.save_password)
        self.assertNotIn("temporary", str(saved.to_dict()))
        window._sync_tools.assert_called_once_with(saved, "temporary")
        window.save_password.set_active.assert_called_with(False)
        self.assertIn("session-only", window._set_status.call_args.args[0])

    def test_failed_lookup_does_not_clear_password(self):
        window = self.window
        window.password_store.load.side_effect = PasswordStoreError("unavailable")
        MainWindow._load_profile(window, window.current_profile())
        window.password_entry.get_text.return_value = ""
        self.assertTrue(MainWindow._save_form(window))
        window.password_store.clear.assert_not_called()
        window.password_store.save.assert_not_called()
