"""Build or verify the complete 2.3+ release manifest from the repository root."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
from zipfile import ZipFile


def digest(path: Path) -> str:
    sha = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            sha.update(chunk)
    return sha.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('version')
    parser.add_argument('--published', action='store_true')
    parser.add_argument('--linux-version', help='Reuse binaries from a previous Linux release')
    args = parser.parse_args()
    version = args.version
    linux = args.linux_version or version
    if not all(re.fullmatch(r'\d+\.\d+\.\d+', v) for v in (version, linux)):
        parser.error('Expected a version such as 2.2.0')
    dist = Path('dist')
    base = f'SSH-Manager-{version}'
    deb = f'ssh-manager_{linux}_amd64.deb'
    windows = f'{base}-Windows-x64.zip'
    apk = f'{base}-Android.apk'
    names = [deb, f'{deb}.sha256', f'ssh-manager-{linux}-1.x86_64.rpm',
             f'ssh-manager-{linux}-1-x86_64.pkg.tar.zst', f'SSH-Manager-{linux}-x86_64.AppImage',
             f'{base}-Windows-x64-Setup.exe', windows, apk]
    for name, required in [
        (windows, {'sshmanager.exe', 'sshcore.dll', 'flutter_windows.dll', 'data/app.so'}),
        (apk, {f'lib/{abi}/libsshcore.so' for abi in ('armeabi-v7a', 'arm64-v8a', 'x86_64')}),
    ]:
        with ZipFile(dist / name) as archive:
            missing = required.difference(archive.namelist())
            if missing or archive.testzip():
                raise SystemExit(f'Invalid archive {name}, missing {missing}')
    hashes = {name: digest(dist / name) for name in sorted(names)}
    if (dist / f'{deb}.sha256').read_text().split() != [hashes[deb], deb]:
        raise SystemExit('Debian checksum mismatch')
    content = ''.join(f'{value}  {name}\n' for name, value in hashes.items())
    manifest = dist / 'SHA256SUMS'
    if not args.published:
        manifest.write_text(content, encoding='ascii')
        print(f'Wrote {manifest} for {len(names)} assets')
        return
    if manifest.read_text() != content:
        raise SystemExit('Local checksum manifest changed')
    hashes[manifest.name] = digest(manifest)
    release = json.loads(subprocess.check_output(
        ['gh', 'release', 'view', f'v{version}', '--json', 'assets,isDraft']))
    remote = {a['name']: a['digest'] for a in release['assets']}
    if release['isDraft'] or remote != {k: f'sha256:{v}' for k, v in hashes.items()}:
        raise SystemExit('Published files or SHA-256 digests differ')
    print(f'Verified all {len(hashes)} published assets')


if __name__ == '__main__':
    main()
