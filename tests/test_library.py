import unittest

from sshmanager.models import ConnectionProfile, filter_profiles, profile_from_address


class LibraryTests(unittest.TestCase):
    def test_address_formats(self):
        for address, host, port in [
            ("dev@host", "host", 22),
            ("dev@host:2222", "host", 2222),
            ("ssh://dev@[2001:db8::2]:2022/", "2001:db8::2", 2022),
        ]:
            profile = profile_from_address(address)
            self.assertEqual((profile.username, profile.host, profile.port), ("dev", host, port))
            self.assertFalse(profile.save_password)

    def test_reject_credentials_options_and_invalid_destinations(self):
        for address in ("dev:password@host", "-o@host", "u@-host", "dev@bad host",
                        "dev@host:0", "dev@host:65536", "dev@host/path", "u@[bad]",
                        "dev@host;cmd", "https://dev@host", "dev@host?foo"):
            with self.subTest(address=address), self.assertRaises(ValueError):
                profile_from_address(address)

    def test_favorites_are_stable_and_search_combines_fields(self):
        profiles = [profile_from_address(f"dev@host{i}:2222") for i in range(3)]
        profiles[2].favorite = True
        profiles[2].tags = "Production"
        profiles[2].notes = "Customer portal"
        self.assertEqual(filter_profiles(profiles, ""), [profiles[2], *profiles[:2]])
        self.assertEqual(filter_profiles(profiles, "prod PORTAL 2222 dev"), profiles[2:])
        self.assertEqual(filter_profiles(profiles, "portal staging"), [])
        self.assertEqual(ConnectionProfile.from_dict(profiles[2].to_dict()), profiles[2])

    def test_old_or_invalid_fields(self):
        for data in ({}, {"tags": [], "favorite": "false"}):
            profile = ConnectionProfile.from_dict(data)
            self.assertFalse(profile.favorite)
            self.assertEqual(profile.tags, "")
