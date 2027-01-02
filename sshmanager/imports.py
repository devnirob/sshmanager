"""Read connection metadata only. Never evaluate SSH configuration directives."""
import csv
import io
import re
import shlex

from .models import profile_from_address


def _openssh(text):
    hosts, fields = [], {}
    for line in [*text.splitlines(), "Host *"]:
        parts = re.split(r"\s*=\s*|\s+", line.strip(), maxsplit=1)
        if len(parts) != 2:
            continue
        key, value = parts[0].lower(), parts[1]
        if key in ("host", "match"):
            for alias in hosts:
                if not any(c in alias for c in "!*?"):
                    yield alias, fields.get("hostname", alias), fields.get("user", ""), fields.get("port", "22"), ""
            hosts = shlex.split(value, comments=True) if key == "host" else []
            fields = {}
        elif hosts and key in ("hostname", "user", "port"):
            tokens = shlex.split(value, comments=True)
            if tokens:
                fields.setdefault(key, tokens[0])


def _moba(text):
    folder = ""
    for line in text.splitlines():
        name, _, value = line.partition("=")
        if name == "SubRep":
            folder = value.replace("\\", "/")
        elif value.startswith("#"):
            fields = value.split("#", 2)[1].split("%")
            if len(fields) >= 4 and fields[0] == "0":
                yield name, fields[1], fields[3], fields[2], folder


def _legacy(text):
    """Read PuTTY .reg exports and SecureCRT SSH2 session INI files."""
    from urllib.parse import unquote

    name = ""
    fields = {}
    for line in [*text.splitlines(), "[]"]:
        if line.startswith("["):
            if name and fields.get("Protocol", "ssh").lower() == "ssh":
                yield name, fields.get("HostName"), fields.get("UserName"), fields.get("PortNumber"), ""
            name = unquote(line.split("\\Sessions\\", 1)[1][:-1]) if "\\Sessions\\" in line else ""
            fields = {}
        match = re.fullmatch(r'"(HostName|UserName|Protocol)"="([^"]*)"', line)
        if match:
            fields[match[1]] = match[2]
        port = re.fullmatch(r'"PortNumber"=dword:([0-9a-fA-F]{1,8})', line)
        if port:
            fields["PortNumber"] = str(int(port[1], 16))
    values = {}
    for line in text.splitlines():
        match = re.fullmatch(r'[SD]:"(Hostname|Username|\[SSH2\] Port|Protocol Name)"=(.*)', line)
        if match:
            values[match[1]] = match[2]
    port = values.get("[SSH2] Port", "16")
    if values.get("Protocol Name", "SSH2") == "SSH2" and re.fullmatch("[0-9a-fA-F]{1,8}", port):
        yield "", values.get("Hostname"), values.get("Username"), str(int(port, 16)), ""


def candidates(text, existing):
    if "[Bookmarks" in text:
        rows = _moba(text)
    elif "Windows Registry Editor" in text or 'S:"Hostname"=' in text or text.startswith("REGEDIT4"):
        rows = _legacy(text)
    elif "," in text.partition("\n")[0]:
        reader = csv.DictReader(io.StringIO(text))
        reader.fieldnames = [key.strip().lower() for key in reader.fieldnames or []]
        rows = ((row.get("name"), row.get("host"), row.get("username") or row.get("user"),
                 row.get("port"), row.get("tags")) for row in reader)
    else:
        rows = _openssh(text)
    seen = {(p.username, p.host.lower(), p.port) for p in existing}
    for name, host, user, port, tags in rows:
        if not host or not user or not re.fullmatch(r"[\w.-]+", user):
            continue
        if ":" in host and not host.startswith("["):
            host = f"[{host}]"
        if not re.fullmatch(r"[\w.-]+|\[[a-fA-F0-9:]+\]", host) or not (port or "22").isdigit():
            continue
        try:
            profile = profile_from_address(f"{user}@{host}:{port or '22'}")
        except ValueError:
            continue
        key = profile.username, profile.host.lower(), profile.port
        if key in seen:
            continue
        profile.name = (name or profile.host).strip() or profile.host
        profile.tags = tags or ""
        if not (profile.name + profile.tags).isprintable():
            continue
        seen.add(key)
        yield profile
