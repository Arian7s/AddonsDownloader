#!/bin/bash

GITHUB_USER="Arian7s"
GITHUB_REPO="AddonsDownloader"
BRANCH="main"
PLUGIN_NAME="enigma2-plugin-extensions-addonsdownloader"
VERSION="3.0"

ADDONS_PATH="/etc/enigma2/addons.json"
BAK_ADDONS="/tmp/addons.json.bak"

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

get_architecture() {
    local arch
    arch=$(uname -m)
    case "$arch" in
        armv7l|armv7*)      echo "armv7l" ;;
        aarch64|arm64)      echo "aarch64" ;;
        mipsel|mips)        echo "mipsel" ;;
        *)
            echo "Unsupported architecture: $arch" >&2
            return 1
            ;;
    esac
}

get_arch_dir() {
    case "$1" in
        armv7l)  echo "arm" ;;
        aarch64) echo "aarch64" ;;
        mipsel)  echo "mipsel" ;;
        *)       echo "$1" ;;
    esac
}

get_python_version() {
    if ! command_exists python3; then
        echo "python3 is not installed" >&2
        return 1
    fi
    python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')"
}

backup_addons() {
    if [ -f "$ADDONS_PATH" ] && [ -s "$ADDONS_PATH" ]; then
        echo "[+] Backing up existing addons.json..."
        cp "$ADDONS_PATH" "$BAK_ADDONS"
    fi
}

restore_addons() {
    if [ -f "$BAK_ADDONS" ]; then
        echo "[+] Restoring your addons.json..."
        cp "$BAK_ADDONS" "$ADDONS_PATH"
        rm -f "$BAK_ADDONS"
    fi
}

restart_enigma2() {
    echo "[+] Restarting Enigma2 in 5 seconds..."
    sleep 5

    if command_exists systemctl; then
        systemctl restart enigma2
    elif command_exists init; then
        init 4 && sleep 2 && init 3
    else
        killall -9 enigma2 2>/dev/null
    fi
}

main() {
    echo "=========================================="
    echo "  AddonsDownloader Installer for Enigma2"
    echo "=========================================="

    local ARCH
    ARCH=$(get_architecture) || exit 1
    echo "[+] Detected architecture: $ARCH"

    local ARCH_DIR
    ARCH_DIR=$(get_arch_dir "$ARCH")
    echo "[+] Architecture directory: $ARCH_DIR"

    local PY_VER
    PY_VER=$(get_python_version) || exit 1
    echo "[+] Detected Python version: $PY_VER"

    case "$PY_VER" in
        3.12|3.13|3.14) ;;
        *)
            echo "[-] Python $PY_VER is not supported. Supported: 3.12, 3.13, 3.14"
            exit 1
            ;;
    esac

    echo "[+] Version: $VERSION"

    local IPK_NAME="${PLUGIN_NAME}_${VERSION}_${ARCH}_py${PY_VER}.ipk"
    local PY_DIR="python${PY_VER//./}"
    local IPK_URL="https://raw.githubusercontent.com/${GITHUB_USER}/${GITHUB_REPO}/refs/heads/${BRANCH}/v${VERSION}/${PY_DIR}/${ARCH_DIR}/${IPK_NAME}"

    echo "[+] IPK file: $IPK_NAME"
    echo "[+] Download URL: $IPK_URL"

    echo "[+] Updating package lists..."
    opkg update

    local TMP_IPK="/tmp/${IPK_NAME}"
    echo "[+] Downloading $IPK_NAME ..."
    if command_exists curl; then
        curl -fL -o "$TMP_IPK" "$IPK_URL"
    elif command_exists wget; then
        wget -O "$TMP_IPK" "$IPK_URL"
    else
        echo "[-] curl or wget is required"
        exit 1
    fi

    if [ $? -ne 0 ] || [ ! -s "$TMP_IPK" ]; then
        echo "[-] Failed to download ipk file"
        rm -f "$TMP_IPK"
        exit 1
    fi

    backup_addons

    echo "[+] Installing $IPK_NAME ..."
    opkg install --force-reinstall --force-overwrite --force-downgrade "$TMP_IPK"
    local INSTALL_STATUS=$?

    if [ $INSTALL_STATUS -ne 0 ]; then
        echo "[-] Installation failed with status $INSTALL_STATUS"
        rm -f "$TMP_IPK"
        restore_addons
        exit 1
    fi

    restore_addons
    rm -f "$TMP_IPK"

    echo "=========================================="
    echo "  AddonsDownloader installed successfully"
    echo "  ByArian"
    echo "=========================================="

    restart_enigma2
}

main "$@"
