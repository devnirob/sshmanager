#!/usr/bin/env bash
set -euo pipefail

if [[ "$#" -ne 1 ]]; then
    echo "Usage: $0 path/to/ssh-manager.deb" >&2
    exit 2
fi

DEB_PATH="$(readlink -f "$1")"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/sshmanager-deb-test.XXXXXX")"
cleanup() {
    rm -rf -- "${TEST_ROOT}"
}
trap cleanup EXIT

dpkg-deb -x "${DEB_PATH}" "${TEST_ROOT}"
VTE_LINK="${TEST_ROOT}/opt/sshmanager/runtime/usr/lib/x86_64-linux-gnu/libvte-2.91.so.0"
LAUNCHER="${TEST_ROOT}/usr/bin/sshmanager"
APP_ROOT="${TEST_ROOT}/opt/sshmanager"

if [[ ! -L "${VTE_LINK}" ]]; then
    echo "Offline runtime is missing the libvte-2.91.so.0 symlink." >&2
    exit 1
fi
if [[ ! -e "${VTE_LINK}" ]]; then
    echo "Offline runtime contains a broken libvte-2.91.so.0 symlink." >&2
    exit 1
fi
if broken_link="$(find "${APP_ROOT}/runtime" -xtype l -print -quit)" && [[ -n "${broken_link}" ]]; then
    echo "Offline runtime contains a broken symlink: ${broken_link#"${TEST_ROOT}"}" >&2
    exit 1
fi

OPENSSL_MODULES="$TEST_ROOT/no-legacy" PYTHONDONTWRITEBYTECODE=1 SSHMANAGER_ROOT="${APP_ROOT}" "${LAUNCHER}" --check
mv "${VTE_LINK}" "${VTE_LINK}.disabled"
if PYTHONDONTWRITEBYTECODE=1 SSHMANAGER_ROOT="${APP_ROOT}" "${LAUNCHER}" --check >/dev/null 2>&1; then
    echo "Runtime check did not detect the missing VTE library link." >&2
    exit 1
fi
mv "${VTE_LINK}.disabled" "${VTE_LINK}"

echo "Offline runtime contains a usable VTE library and detects its absence."
