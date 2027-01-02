import io
import stat
import unittest
from unittest.mock import Mock

from sshmanager.imports import candidates
from sshmanager.models import profile_from_address
from sshmanager.sftp import SFTPService, SFTPError
from sshmanager.system_ssh import forwarding_args


class WorkspaceTests(unittest.TestCase):
    def test_csv(self):
        data = "name,host,user,port,tags,password\na,db,me,22,PROD,secret\nb,db,me,,other,secret\nx,-V,x,,,\n"
        p, = candidates(data, [])
        self.assertTrue(p.production)
        self.assertNotIn("secret", str(p))
        self.assertFalse(p.save_password)
        self.assertEqual(list(candidates(data, [p])), [])

    def test_moba(self):
        data = "[Bookmarks]\nSubRep=Lab\\East\na=#0%db%2222%me%unused#x\nb=#1%db%22%me"
        p, = candidates(data, [])
        self.assertEqual((p.tags, p.port, p.username), ("Lab/East", 2222, "me"))

    def test_openssh(self):
        data = "Host *\n User ignored\nHost alias\n HostName ::1\n User me\n ProxyCommand ignore\n Match exec bad\n User ignored"
        p, = candidates(data, [])
        self.assertEqual((p.name, p.host, p.username), ("alias", "::1", "me"))
        self.assertFalse(p.jump_host)

    def test_forwarding(self):
        self.assertEqual(forwarding_args("D", 1080, "", 0)[-2:], ["-D", "127.0.0.1:1080"])
        for kind in ("L", "R"):
            self.assertEqual(forwarding_args(kind, 8080, "db", 80)[-1], "127.0.0.1:8080:db:80")
            with self.assertRaises(ValueError):
                forwarding_args(kind, 22, "bad:target", 22)

    def test_editor_conflict_and_commit(self):
        service = SFTPService(profile_from_address("a@host"))
        sftp = Mock()
        service._require_connection = Mock(return_value=sftp)
        sftp.lstat.return_value.st_mode = stat.S_IFREG | 0o640
        sftp.open.return_value = Mock()
        sftp.open.return_value.__enter__ = Mock(return_value=Mock())
        sftp.open.return_value.__exit__ = Mock(return_value=False)
        service.read_text = Mock(side_effect=["new", "changed", "new", "old"])
        with self.assertRaises(SFTPError):
            service.replace_text("/a", "old", "new")
        sftp.posix_rename.assert_not_called()
        sftp.remove.assert_called_once()
        service.replace_text("/a", "old", "new")
        sftp.posix_rename.assert_called_once()
        self.assertEqual(sftp.chmod.call_args.args[1], 0o640)

    def test_editor_binary(self):
        service = SFTPService(profile_from_address("a@host"))
        sftp = Mock()
        service._require_connection = Mock(return_value=sftp)
        sftp.lstat.return_value.st_mode = stat.S_IFREG | 0o644
        sftp.open.return_value = io.BytesIO(b"data\x00")
        with self.assertRaises(SFTPError):
            service.read_text("/a")

    def test_legacy(self):
        reg = r'''Windows Registry Editor Version 5.00
[HKEY_CURRENT_USER\Software\SimonTatham\PuTTY\Sessions\Web%20One]
"HostName"="web"
"UserName"="me"
"PortNumber"=dword:000008ae'''
        p, = candidates(reg, [])
        self.assertEqual((p.name, p.port), ("Web One", 2222))
        ini = 'S:"Hostname"=db\nS:"Username"=me\nD:"[SSH2] Port"=00000016'
        p, = candidates(ini, [])
        self.assertEqual((p.host, p.port), ("db", 22))
