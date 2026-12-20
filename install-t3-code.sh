#!/usr/bin/env bash
# install-t3-code.sh — Installs the newest official T3 Code + T3 Code Extensions on Linux
# combined into ONE clean app named simply "T3 Code" (official icon, no Beta, no Extensions).
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  echo "Error: Run this as your normal desktop user (do NOT put sudo in front)." >&2
  exit 1
fi

for cmd in git curl tar; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: '$cmd' is required. Install it first (e.g. sudo apt install -y $cmd)." >&2
    exit 1
  fi
done

UNAME_ARCH="$(uname -m)"
case "$UNAME_ARCH" in
  x86_64|amd64)
    APPIMAGE_ARCH="x86_64"
    NODE_ARCH="x64"
    ;;
  aarch64|arm64)
    APPIMAGE_ARCH="arm64"
    NODE_ARCH="arm64"
    ;;
  *)
    echo "Error: Unsupported Linux architecture: $UNAME_ARCH (expected x86_64 or arm64)." >&2
    exit 1
    ;;
esac

SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
EXT_REPO="$HOME/t3code-extensions"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
TMP_DIR="$(mktemp -d /tmp/t3-code-install-XXXXXX)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "==> 1. Ensuring Node.js 24+ is available for install & syntax verification..."
NODE_BIN=""
if command -v node >/dev/null 2>&1; then
  NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)"
  if [ "$NODE_MAJOR" -ge 24 ]; then
    NODE_BIN="$(command -v node)"
    echo "    Using system Node $(node -v)"
  fi
fi

if [ -z "$NODE_BIN" ]; then
  echo "    System Node is missing or < 24; fetching temporary Node 24 into $TMP_DIR..."
  NODE_TAR="$(curl -fsSL https://nodejs.org/dist/latest-v24.x/SHASUMS256.txt | grep -oE "node-v24\.[0-9]+\.[0-9]+-linux-${NODE_ARCH}\.tar\.xz" | head -n1)"
  if [ -z "$NODE_TAR" ]; then
    echo "Error: Could not resolve latest Node 24 Linux tarball for $NODE_ARCH." >&2
    exit 1
  fi
  curl -fL --progress-bar "https://nodejs.org/dist/latest-v24.x/${NODE_TAR}" | tar -xJ -C "$TMP_DIR"
  NODE_BIN="$(echo "$TMP_DIR"/node-v24.*-linux-"$NODE_ARCH"/bin/node)"
  echo "    Temporary Node ready: $("$NODE_BIN" -v)"
fi

echo "==> 2. Fetching latest T3 Code Extensions host..."
if [ -d "$EXT_REPO/.git" ]; then
  git -C "$EXT_REPO" fetch --tags origin
  git -C "$EXT_REPO" checkout main
  git -C "$EXT_REPO" reset --hard origin/main
else
  rm -rf "$EXT_REPO"
  git clone https://github.com/ZiHao256/t3code-extensions.git "$EXT_REPO"
fi

T3_VERSION="$("$NODE_BIN" -p 'require(process.argv[1]).t3Version' "$EXT_REPO/package.json")"
EXT_VERSION="$("$NODE_BIN" -p 'require(process.argv[1]).version' "$EXT_REPO/package.json")"
echo "    Latest compatible bundle: T3 Code v${T3_VERSION} + Extensions host v${EXT_VERSION}"

echo "==> 3. Downloading official T3 Code v${T3_VERSION} (${APPIMAGE_ARCH})..."
APPIMAGE_PATH="$TMP_DIR/T3-Code-${T3_VERSION}-${APPIMAGE_ARCH}.AppImage"
curl -fL --progress-bar \
  "https://github.com/pingdotgg/t3code/releases/download/v${T3_VERSION}/T3-Code-${APPIMAGE_ARCH}.AppImage" \
  -o "$APPIMAGE_PATH"

echo "==> 4. Installing unified T3 Code (official app + Extensions + AppArmor sandbox)..."
# Ensure no old copy blocks fresh install
if [ -d "$XDG_DATA_HOME/t3code-extensions" ]; then
  (cd "$EXT_REPO" && "$NODE_BIN" install.cjs uninstall) || true
fi
(cd "$EXT_REPO" && "$NODE_BIN" install.cjs install "$APPIMAGE_PATH")

echo "==> 5. Rebranding into one clean app called 'T3 Code'..."
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/rebrand-t3-code.cjs" ]; then
  REBRAND_JS="$SCRIPT_DIR/rebrand-t3-code.cjs"
else
  REBRAND_JS="$TMP_DIR/rebrand-t3-code.cjs"
  curl -fsSL "https://raw.githubusercontent.com/vjsworld/t3-code-linux/main/rebrand-t3-code.cjs" -o "$REBRAND_JS"
fi
"$NODE_BIN" "$REBRAND_JS" "$EXT_REPO"

echo "==> 6. Refreshing Linux launcher, icon cache, and t3code:// URL handler..."
APP_MENU_DIR="$XDG_DATA_HOME/applications"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_MENU_DIR" 2>/dev/null || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f "$XDG_DATA_HOME/icons/hicolor" 2>/dev/null || true
command -v xdg-mime >/dev/null 2>&1 && xdg-mime default t3code-extensions.desktop x-scheme-handler/t3code 2>/dev/null || true

echo "==> 7. Verifying installation..."
(cd "$EXT_REPO" && "$NODE_BIN" install.cjs status)

echo ""
echo "================================================================"
echo "  Installed: T3 Code (v${T3_VERSION} with Extensions v${EXT_VERSION})"
echo "  Open from your Applications menu as:  T3 Code"
echo "  Or run in terminal:                   t3-code"
echo "  Settings -> Extensions is built right in!"
echo "================================================================"
