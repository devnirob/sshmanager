#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(PYTHONPATH="${ROOT_DIR}" python3 -c 'from sshmanager.config import VERSION; print(VERSION)')"
ARCH="$(dpkg --print-architecture)"
TRIPLET="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
PACKAGE_NAME="ssh-manager_${VERSION}_${ARCH}"
OUTPUT="${ROOT_DIR}/dist/${PACKAGE_NAME}.deb"
APP_ID="io.github.nirob.SSHManager"
RUNTIME_SOURCE_ROOT="${RUNTIME_SOURCE_ROOT:-}"

if [[ "${ARCH}" != "amd64" ]]; then
    echo "This offline builder currently supports amd64; detected ${ARCH}." >&2
    exit 1
fi

for command in dpkg-deb dpkg-architecture ldd file realpath; do
    if ! command -v "${command}" >/dev/null 2>&1; then
        echo "Missing build command: ${command}" >&2
        exit 1
    fi
done

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sshmanager-deb.XXXXXX")"
cleanup() {
    if [[ "${KEEP_BUILD:-0}" == "1" ]]; then
        echo "Kept staging tree for inspection: ${BUILD_DIR}"
    else
        rm -rf -- "${BUILD_DIR}"
    fi
}
trap cleanup EXIT
PACKAGE_ROOT="${BUILD_DIR}/package"
APP_ROOT="${PACKAGE_ROOT}/opt/sshmanager"
RUNTIME_ROOT="${APP_ROOT}/runtime"

mkdir -p \
    "${PACKAGE_ROOT}/DEBIAN" \
    "${APP_ROOT}/app" \
    "${RUNTIME_ROOT}/usr/bin" \
    "${RUNTIME_ROOT}/usr/lib/${TRIPLET}" \
    "${RUNTIME_ROOT}/usr/lib/python3/dist-packages" \
    "${PACKAGE_ROOT}/usr/bin" \
    "${PACKAGE_ROOT}/usr/share/applications" \
    "${PACKAGE_ROOT}/usr/share/doc/ssh-manager" \
    "${PACKAGE_ROOT}/usr/share/icons/hicolor/scalable/apps" \
    "${PACKAGE_ROOT}/usr/share/metainfo" \
    "${ROOT_DIR}/dist"

cp -a "${ROOT_DIR}/sshmanager" "${APP_ROOT}/app/sshmanager"
find "${APP_ROOT}/app" -type d -name __pycache__ -prune -exec rm -rf -- {} +

runtime_destination_path() {
    local source="$1"
    local destination="${RUNTIME_ROOT}${source}"
    if [[ -n "${RUNTIME_SOURCE_ROOT}" && "${source}" == "${RUNTIME_SOURCE_ROOT}"/* ]]; then
        destination="${RUNTIME_ROOT}${source#"${RUNTIME_SOURCE_ROOT}"}"
    fi
    printf '%s\n' "${destination}"
}

copy_runtime_path() {
    local source="$1"
    if [[ ! -e "${source}" && ! -L "${source}" ]]; then
        return
    fi
    local destination
    destination="$(runtime_destination_path "${source}")"
    mkdir -p "$(dirname "${destination}")"
    cp -a "${source}" "${destination}"
    if [[ -L "${source}" ]]; then
        local resolved
        resolved="$(readlink -f "${source}")"
        local resolved_destination
        resolved_destination="$(runtime_destination_path "${resolved}")"
        mkdir -p "$(dirname "${resolved_destination}")"
        cp -a "${resolved}" "${resolved_destination}"
        local relative_target
        relative_target="$(realpath --relative-to="$(dirname "${destination}")" "${resolved_destination}")"
        ln -sfn "${relative_target}" "${destination}"
    fi
}

runtime_source_path() {
    local path="$1"
    if [[ -n "${RUNTIME_SOURCE_ROOT}" && -e "${RUNTIME_SOURCE_ROOT}${path}" ]]; then
        printf '%s\n' "${RUNTIME_SOURCE_ROOT}${path}"
    else
        printf '%s\n' "${path}"
    fi
}

declare -A SEEN_ELF=()
if [[ -n "${BASE_DEB:-}" ]]; then
    # Only reuse a release runtime with a known digest. Never import app code or scripts.
    echo "ce3fff100fe48cd0ad9755c8f722db61481aa671016b18716868e52e651f27cd  $BASE_DEB" | sha256sum -c -
    dpkg-deb --fsys-tarfile "$BASE_DEB" | tar -x -C "$PACKAGE_ROOT" \
        ./opt/sshmanager/runtime ./usr/share/doc/ssh-manager/third-party
else
# Private Python runtime and the Python packages used by the application.
PYTHON_BINARY="$(readlink -f "$(command -v python3)")"
copy_runtime_path "${PYTHON_BINARY}"
ln -s "$(basename "${PYTHON_BINARY}")" "${RUNTIME_ROOT}/usr/bin/python3"
cp -a /usr/lib/python3.* "${RUNTIME_ROOT}/usr/lib/"

shopt -s nullglob
PYTHON_MODULE_PATTERNS=(
    gi 'gi-*.egg-info' 'PyGObject-*.dist-info'
    cairo 'pycairo-*.egg-info' 'pycairo-*.dist-info'
    paramiko 'paramiko-*.egg-info' 'paramiko-*.dist-info'
    cryptography 'cryptography-*.egg-info' 'cryptography-*.dist-info'
    bcrypt 'bcrypt-*.egg-info' 'bcrypt-*.dist-info'
    nacl 'PyNaCl-*.egg-info' 'PyNaCl-*.dist-info'
    invoke 'invoke-*.egg-info' 'invoke-*.dist-info'
    '_cffi_backend*.so'
)
for pattern in "${PYTHON_MODULE_PATTERNS[@]}"; do
    sources=()
    if [[ -n "${RUNTIME_SOURCE_ROOT}" ]]; then
        mapfile -t sources < <(compgen -G "${RUNTIME_SOURCE_ROOT}/usr/lib/python3/dist-packages/${pattern}" || true)
    fi
    if (( ${#sources[@]} == 0 )); then
        mapfile -t sources < <(compgen -G "/usr/lib/python3/dist-packages/${pattern}" || true)
    fi
    for source in "${sources[@]}"; do
        cp -a "${source}" "${RUNTIME_ROOT}/usr/lib/python3/dist-packages/"
    done
done
shopt -u nullglob

# GI metadata, GTK/VTE/Secret data, icon themes, and dynamically loaded modules.
cp -a "/usr/lib/${TRIPLET}/girepository-1.0" "${RUNTIME_ROOT}/usr/lib/${TRIPLET}/"
VTE_TYPELIB="$(runtime_source_path "/usr/lib/${TRIPLET}/girepository-1.0/Vte-2.91.typelib")"
if [[ "${VTE_TYPELIB}" != "/usr/lib/${TRIPLET}/girepository-1.0/Vte-2.91.typelib" ]]; then
    cp -a "${VTE_TYPELIB}" "${RUNTIME_ROOT}/usr/lib/${TRIPLET}/girepository-1.0/"
fi
for source in \
    "/usr/lib/${TRIPLET}/gtk-3.0" \
    "/usr/lib/${TRIPLET}/gdk-pixbuf-2.0" \
    "/usr/lib/${TRIPLET}/gio/modules" \
    /usr/share/glib-2.0/schemas \
    /usr/share/themes/Adwaita \
    /usr/share/icons/Adwaita \
    /usr/share/mime; do
    if [[ -e "${source}" ]]; then
        cp -a --parents "${source}" "${RUNTIME_ROOT}"
    fi
done

# SSH executables are bundled so password, key, agent, and jump-host sessions do
# not require openssh-client or sshpass to be downloaded during installation.
copy_runtime_path /usr/bin/ssh
copy_runtime_path /usr/bin/sshpass
if [[ -d /usr/lib/openssh ]]; then
    cp -a --parents /usr/lib/openssh "${RUNTIME_ROOT}"
fi

NATIVE_SEEDS=(
    "/usr/lib/${TRIPLET}/libgtk-3.so.0"
    "$(runtime_source_path "/usr/lib/${TRIPLET}/libvte-2.91.so.0")"
    "/usr/lib/${TRIPLET}/libsecret-1.so.0"
    "${PYTHON_BINARY}"
    /usr/bin/ssh
    /usr/bin/sshpass
)

# Copy every non-glibc shared-library dependency of the runtime and its plugins.
# glibc remains the only base-system dependency and is present on Debian/Ubuntu.
ELF_QUEUE=()
for seed in "${NATIVE_SEEDS[@]}"; do
    if [[ -e "${seed}" || -L "${seed}" ]]; then
        copy_runtime_path "${seed}"
        ELF_QUEUE+=("${seed}")
    fi
done
while IFS= read -r candidate; do
    ELF_QUEUE+=("${candidate}")
done < <(find \
    /usr/lib/python3/dist-packages/gi \
    /usr/lib/python3/dist-packages/cairo \
    /usr/lib/python3/dist-packages/cryptography \
    /usr/lib/python3/dist-packages/bcrypt \
    /usr/lib/python3/dist-packages/nacl \
    "/usr/lib/${TRIPLET}/gtk-3.0" \
    "/usr/lib/${TRIPLET}/gdk-pixbuf-2.0" \
    "/usr/lib/${TRIPLET}/gio/modules" \
    -type f -exec file {} + 2>/dev/null | awk -F: '/ELF/{print $1}')

queue_index=0
while (( queue_index < ${#ELF_QUEUE[@]} )); do
    elf="${ELF_QUEUE[queue_index]}"
    ((queue_index += 1))
    elf="$(readlink -f "${elf}")"
    [[ -n "${SEEN_ELF[${elf}]:-}" ]] && continue
    SEEN_ELF["${elf}"]=1
    copy_runtime_path "${elf}"
    while IFS= read -r library; do
        case "$(basename "${library}")" in
            libc.so.*|libm.so.*|libpthread.so.*|libdl.so.*|librt.so.*|libresolv.so.*|libutil.so.*|ld-linux-*.so.*)
                continue
                ;;
        esac
        copy_runtime_path "${library}"
        ELF_QUEUE+=("${library}")
    done < <(ldd "${elf}" 2>/dev/null | awk '/=> \//{print $3} /^\//{print $1}' | sort -u)
done

fi

# Leave unrelated desktop application icons on the build machine.
if [[ -d "$RUNTIME_ROOT/usr/share/icons/hicolor" ]]; then
    rm -rf -- "$RUNTIME_ROOT/usr/share/icons/hicolor"
fi
fonts="$RUNTIME_ROOT/usr/share/fonts"
mkdir -p "$fonts"
install -m 0644 /usr/share/fonts/truetype/noto/NotoSans*-Regular.ttf "$fonts/"
test -s "$fonts/NotoSansBengali-Regular.ttf"
cat > "$fonts/fonts.conf" <<'FONTS'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <dir prefix="relative">.</dir>
  <cachedir prefix="xdg">fontconfig</cachedir>
</fontconfig>
FONTS

# Debian links sitecustomize to an optional host file absent on other distributions.
find "$RUNTIME_ROOT/usr/lib" -name sitecustomize.py -type l -lname "/etc/*" -delete

# Directories copied above can contain symlinks whose targets live elsewhere
# in the merged-/usr host filesystem. Copy and retarget those dependencies so
# every link resolves within the private runtime rather than through the host.
while IFS= read -r broken_link; do
    logical_path="${broken_link#"${RUNTIME_ROOT}"}"
    original="$(runtime_source_path "${logical_path}")"
    if [[ -L "${original}" && -e "${original}" ]]; then
        copy_runtime_path "${original}"
    fi
done < <(find "${RUNTIME_ROOT}" -xtype l -print)

if broken_link="$(find "${RUNTIME_ROOT}" -xtype l -print -quit)" && [[ -n "${broken_link}" ]]; then
    echo "Private runtime contains an unresolved symlink: ${broken_link#"${RUNTIME_ROOT}"}" >&2
    exit 1
fi

# Make module caches relocatable to the fixed private installation prefix.
while IFS= read -r cache; do
    sed -i "s#${RUNTIME_ROOT}#/opt/sshmanager/runtime#g; s#\"/usr/#\"/opt/sshmanager/runtime/usr/#g" "${cache}"
done < <(find "${RUNTIME_ROOT}" -type f \( -name loaders.cache -o -name immodules.cache \))

find "${RUNTIME_ROOT}" -type d -name __pycache__ -prune -exec rm -rf -- {} +

cat > "${PACKAGE_ROOT}/usr/bin/sshmanager" <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail
APP_ROOT="${SSHMANAGER_ROOT:-/opt/sshmanager}"
RUNTIME="${APP_ROOT}/runtime"
TRIPLET="x86_64-linux-gnu"
export FONTCONFIG_FILE="$RUNTIME/usr/share/fonts/fonts.conf"
export PYTHONDONTWRITEBYTECODE=1
# The private runtime must not depend on a system legacy OpenSSL provider.
export CRYPTOGRAPHY_OPENSSL_NO_LEGACY=1
export PYTHONHOME="${RUNTIME}/usr"
export PYTHONPATH="${APP_ROOT}/app:${RUNTIME}/usr/lib/python3/dist-packages"
export LD_LIBRARY_PATH="${RUNTIME}/lib/${TRIPLET}:${RUNTIME}/usr/lib/${TRIPLET}:${RUNTIME}/usr/lib/${TRIPLET}/gvfs${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
export GI_TYPELIB_PATH="${RUNTIME}/usr/lib/${TRIPLET}/girepository-1.0"
export GSETTINGS_SCHEMA_DIR="${RUNTIME}/usr/share/glib-2.0/schemas"
export GIO_EXTRA_MODULES="${RUNTIME}/usr/lib/${TRIPLET}/gio/modules"
export GTK_PATH="${RUNTIME}/usr/lib/${TRIPLET}/gtk-3.0"
export GTK_IM_MODULE_FILE="$GTK_PATH/3.0.0/immodules.cache"
export GDK_PIXBUF_MODULE_FILE="${RUNTIME}/usr/lib/${TRIPLET}/gdk-pixbuf-2.0/2.10.0/loaders.cache"
export XDG_DATA_DIRS="${RUNTIME}/usr/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
if [[ "$APP_ROOT" != /opt/sshmanager ]]; then
    # AppImages mount at a different path on each launch.
    cache=$(mktemp -d)
    trap 'rm -rf -- "$cache"' EXIT
    sed "s|/opt/sshmanager/|$APP_ROOT/|g" "$GDK_PIXBUF_MODULE_FILE" > "$cache/loaders"
    sed "s|/opt/sshmanager/|$APP_ROOT/|g" "$GTK_IM_MODULE_FILE" > "$cache/immodules"
    export GDK_PIXBUF_MODULE_FILE="$cache/loaders" GTK_IM_MODULE_FILE="$cache/immodules"
    export PATH="${RUNTIME}/usr/bin:${PATH}"
    "${RUNTIME}/usr/bin/python3" -P -m sshmanager "$@"
    exit $?
fi
export PATH="${RUNTIME}/usr/bin:${PATH}"
exec "${RUNTIME}/usr/bin/python3" -P -m sshmanager "$@"
LAUNCHER
chmod 0755 "${PACKAGE_ROOT}/usr/bin/sshmanager"

install -m 0644 "${ROOT_DIR}/data/sshmanager.desktop" "${PACKAGE_ROOT}/usr/share/applications/${APP_ID}.desktop"
install -m 0644 "${ROOT_DIR}/data/sshmanager.svg" "${PACKAGE_ROOT}/usr/share/icons/hicolor/scalable/apps/${APP_ID}.svg"
install -m 0644 "${ROOT_DIR}/data/${APP_ID}.metainfo.xml" "${PACKAGE_ROOT}/usr/share/metainfo/${APP_ID}.metainfo.xml"
install -m 0644 "${ROOT_DIR}/LICENSE" "${PACKAGE_ROOT}/usr/share/doc/ssh-manager/copyright"
install -m 0644 "${ROOT_DIR}/README.md" "${PACKAGE_ROOT}/usr/share/doc/ssh-manager/README.md"
install -m 0644 "${ROOT_DIR}/SECURITY.md" "${PACKAGE_ROOT}/usr/share/doc/ssh-manager/SECURITY.md"
install -m 0644 "${ROOT_DIR}/SECURITY_AUDIT.md" "${PACKAGE_ROOT}/usr/share/doc/ssh-manager/SECURITY_AUDIT.md"
install -m 0644 "${ROOT_DIR}/CHANGELOG.md" "${PACKAGE_ROOT}/usr/share/doc/ssh-manager/CHANGELOG.md"

# Retain copyright notices for every discoverable package represented in the
# private runtime, plus data-only packages that do not own an ELF seed.
BUNDLED_PACKAGES=(
    fonts-noto-core fonts-noto-mono
    python3.13-minimal python3.13 python3-gi python3-cairo python3-paramiko \
    python3-bcrypt python3-cryptography python3-nacl libgtk-3-0t64 \
    libgtk-3-common libvte-2.91-0 libvte-2.91-common libsecret-1-0 \
    adwaita-icon-theme hicolor-icon-theme shared-mime-info openssh-client sshpass
)
for elf in "${!SEEN_ELF[@]}"; do
    while IFS= read -r owner; do
        [[ -n "${owner}" ]] && BUNDLED_PACKAGES+=("${owner%%:*}")
    done < <(dpkg-query -S "${elf}" 2>/dev/null | sed 's/: .*//' || true)
done
mapfile -t BUNDLED_PACKAGES < <(printf '%s\n' "${BUNDLED_PACKAGES[@]}" | sort -u)
for package in "${BUNDLED_PACKAGES[@]}"; do
    copyright="/usr/share/doc/${package}/copyright"
    if [[ -f "${copyright}" ]]; then
        install -D -m 0644 "${copyright}" "${PACKAGE_ROOT}/usr/share/doc/ssh-manager/third-party/${package}.copyright"
    fi
done

find "${PACKAGE_ROOT}" -type d -exec chmod 0755 {} +
find "${APP_ROOT}/app" -type f -exec chmod 0644 {} +
find "${RUNTIME_ROOT}" -type f -perm /022 -exec chmod go-w {} +

INSTALLED_SIZE="$(du -sk "${PACKAGE_ROOT}" | awk '{print $1}')"
cat > "${PACKAGE_ROOT}/DEBIAN/control" <<CONTROL
Package: ssh-manager
Version: ${VERSION}
Section: net
Priority: optional
Architecture: ${ARCH}
Depends: libc6 (>= 2.39)
Recommends: gnome-keyring
Installed-Size: ${INSTALLED_SIZE}
Maintainer: Devnirob <robni6970@gmail.com>
Homepage: https://github.com/devnirob/sshmanager
Description: Tabbed SSH terminal and SFTP client for Linux
 A MobaXterm and FileZilla alternative for Linux with saved server profiles,
 independent SSH/SFTP tabs, secure host-key verification, and dual-pane file
 management. Includes a private offline runtime; no dependency download is
 needed on a compatible amd64 Debian or Ubuntu desktop.
CONTROL

cat > "${PACKAGE_ROOT}/DEBIAN/postinst" <<'POSTINST'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
exit 0
POSTINST
chmod 0755 "${PACKAGE_ROOT}/DEBIAN/postinst"
cp "${PACKAGE_ROOT}/DEBIAN/postinst" "${PACKAGE_ROOT}/DEBIAN/postrm"

# This check uses only the private runtime staged into the package.
PYTHONDONTWRITEBYTECODE=1 SSHMANAGER_ROOT="${APP_ROOT}" "${PACKAGE_ROOT}/usr/bin/sshmanager" --check

dpkg-deb --threads-max=3 -z4 --root-owner-group --build "${PACKAGE_ROOT}" "${OUTPUT}"
bash "${ROOT_DIR}/tests/test_deb_runtime.sh" "${OUTPUT}"
(
    cd "${ROOT_DIR}/dist"
    sha256sum "$(basename "${OUTPUT}")" > "$(basename "${OUTPUT}").sha256"
    chmod 0644 "$(basename "${OUTPUT}").sha256"
)
echo "Built offline package: dist/$(basename "${OUTPUT}")"
du -h "${OUTPUT}"
echo "Install without network access: sudo apt install --no-install-recommends ./dist/$(basename "${OUTPUT}")"
