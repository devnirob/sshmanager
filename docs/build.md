# Building on Linux

For source installs use Python 3.10+, GTK 3, PyGObject, VTE 2.91, libsecret, Paramiko, OpenSSH and sshpass. On Debian 13 install the following packages and run from the project root.

```sh
sudo apt install python3-gi python3-cairo python3-paramiko gir1.2-gtk-3.0 gir1.2-vte-2.91 gir1.2-secret-1 openssh-client sshpass fonts-noto-core fonts-noto-mono
./test.sh
python3 -m sshmanager --check
./install.sh
```

For a Debian package use a clean amd64 Debian 13 build machine with dpkg-dev, file and the runtime dependencies installed. Run `bash build-deb.sh`. To reuse the checksum-pinned 2.1.3 runtime and third-party notices, download that release and run `BASE_DEB="$PWD/dist/ssh-manager_2.1.3_amd64.deb" bash build-deb.sh`.

The optional second stage uses rpmbuild, bsdtar, zstd, mksquashfs and a local copy of the [AppImage type 2 runtime](https://github.com/AppImage/type2-runtime/releases) for x86-64. The script verifies the pinned runtime digest. Review any upstream changes before updating that digest.

```sh
APPIMAGE_RUNTIME=/path/to/runtime-x86_64 bash build-linux.sh
```

The packaging tests run the extracted launcher and check detection of a missing VTE library. Verify distribution-specific installation separately.
