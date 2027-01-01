#!/usr/bin/env bash
# Repackage the tested amd64 Debian payload. Use a trusted local package.
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
dist="$root/dist"
version="$(cd "$root" && python3 -c 'from sshmanager.config import VERSION;print(VERSION)')"
deb="$dist/ssh-manager_${version}_amd64.deb"
runtime="${APPIMAGE_RUNTIME:?Set APPIMAGE_RUNTIME to the official type2 runtime-x86_64}"
echo "617aa77314d57c8b8e4fae9c3f0b35af7b30d5529cb69e98f64f92510ed98a46  $runtime" | sha256sum -c -
(cd "$dist" && sha256sum -c "$(basename "$deb").sha256")
dir="$(mktemp -d)"
trap 'rm -rf -- "$dir"' EXIT
dpkg-deb -x "$deb" "$dir/tree"
cd "$dir/tree"
mkdir -p usr/share/licenses/ssh-manager
cp usr/share/doc/ssh-manager/copyright usr/share/licenses/ssh-manager/LICENSE
cat > "$dir/ssh-manager.spec" <<SPEC
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
Name: ssh-manager
Version: $version
Release: 1
Summary: Tabbed SSH terminals and dual-pane SFTP for Linux
License: MIT AND LicenseRef-Bundled
URL: https://github.com/devnirob/sshmanager
AutoReqProv: no
Requires: glibc >= 2.39
Requires: bash
Requires: fontconfig
%description
SSH Manager with a private Python, OpenSSH, GTK and VTE runtime.
See /usr/share/doc/ssh-manager/third-party for bundled library licenses.
%install
mkdir -p %{buildroot}
cp -a "$dir/tree/opt" "$dir/tree/usr" %{buildroot}/
%files
/opt/sshmanager
/usr/bin/sshmanager
/usr/share/applications/*.desktop
/usr/share/icons/hicolor/scalable/apps/*.svg
/usr/share/doc/ssh-manager
/usr/share/licenses/ssh-manager
/usr/share/metainfo/*.xml
SPEC
rpmbuild -bb --define "_dbpath $dir/db" --define "_tmppath $dir" --define "_topdir $dir/rpm" --define "_binary_payload w12.zstdio" "$dir/ssh-manager.spec"
rpm="$dist/ssh-manager-$version-1.x86_64.rpm"
cp "$dir/rpm/RPMS/x86_64/"*.rpm "$rpm"
rpm --define "_dbpath $dir/db" -K "$rpm"

arch="$dist/ssh-manager-$version-1-x86_64.pkg.tar.zst"
cat > .PKGINFO <<INFO
pkgname = ssh-manager
pkgbase = ssh-manager
pkgver = $version-1
pkgdesc = Tabbed SSH terminals and dual-pane SFTP with a bundled runtime
url = https://github.com/devnirob/sshmanager
builddate = $(date +%s)
packager = Devnirob
size = $(du -sb opt usr | awk '{n+=$1}END{print n}')
arch = x86_64
license = MIT
depend = bash
depend = glibc>=2.39
depend = fontconfig
INFO
bsdtar --uid 0 --gid 0 --uname root --gname root --format=mtree --options='!all,type,uid,gid,mode,time,size,link,sha256' -cf - .PKGINFO opt usr | gzip -n > .MTREE
bsdtar --uid 0 --gid 0 --uname root --gname root -cf - .PKGINFO .MTREE opt usr | zstd -q -f -T2 -12 -o "$arch"
zstd -t "$arch"
rm .PKGINFO .MTREE

id=io.github.nirob.SSHManager
cp "usr/share/applications/$id.desktop" .
cp "usr/share/icons/hicolor/scalable/apps/$id.svg" .
ln -s "$id.svg" .DirIcon
cat > AppRun <<'APPRUN'
#!/bin/bash
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
export SSHMANAGER_ROOT="$here/opt/sshmanager"
export XDG_DATA_DIRS="$here/usr/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
exec "$here/usr/bin/sshmanager" "$@"
APPRUN
chmod +x AppRun
app="$dist/SSH-Manager-$version-x86_64.AppImage"
mksquashfs . "$dir/image" -quiet -no-progress -all-root -noappend -processors 3 -comp zstd -Xcompression-level 13
cat "$runtime" "$dir/image" > "$app"
chmod +x "$app"
"$app" --appimage-extract-and-run --check
