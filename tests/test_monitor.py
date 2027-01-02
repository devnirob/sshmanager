import unittest
from unittest.mock import Mock
from sshmanager.monitor import Sample, sample, PROBE


class MonitoringTests(unittest.TestCase):
    def test_usage(self):
        reading = Sample.parse("100 50\n200 130\n72\n91\n600\n0.5")
        self.assertEqual(reading, Sample(20, 72, 91, 600, 0.5))

    def test_incomplete_and_invalid_values(self):
        for text in ("", "100 50 100 50 1 1 1 1", "10 5 20 10 0 101 1 0",
                     "10 5 20 10 1 1 10 nan", "10 5 20 16 1 1 1 1"):
            with self.assertRaises(ValueError):
                Sample.parse(text)

    def test_reuse_connection_and_close_channel(self):
        service = Mock()
        out = Mock()
        service.ssh.exec_command.return_value = (None, out, None)
        out.channel.recv.side_effect = [b"100 50 200 ", b"130 72 91 600 0.5", b""]
        self.assertEqual(sample(service).disk, 91)
        service.connect.assert_not_called()
        service.ssh.exec_command.assert_called_once_with(PROBE, timeout=10)
        out.channel.close.assert_called_once()

    def test_output_limit(self):
        service = Mock()
        out = Mock()
        service.ssh.exec_command.return_value = (None, out, None)
        out.channel.recv.side_effect = [b"x" * 1024, b"y"]
        with self.assertRaises(ValueError):
            sample(service)
        out.channel.close.assert_called_once()
