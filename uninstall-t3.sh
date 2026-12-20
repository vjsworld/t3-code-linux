#!/usr/bin/env bash
# uninstall-t3.sh — Cleanly uninstalls all T3 Code apps on Linux
# (official T3 Code / T3 Code Beta + T3 Code Extensions) while KEEPING ~/.t3 data intact.
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  echo "Error: Run this as your normal desktop user (do NOT put sudo in front)." >&2
  exit 1
fi

XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
APP_DIR="$XDG_DATA_HOME/t3code-extensions"
APP_MENU_DIR="$XDG_DATA_HOME/applications"
APPARMOR_PROFILE="/etc/apparmor.d/t3code-extensions-$(id -u)"

echo "==> 1. Stopping any running T3 Code / T3 Code Extensions processes..."
for pat in "t3code-extensions/app/t3code" "/opt/T3 Code" "T3-Code-.*AppImage" "/t3code( |$)"; do
  pkill -TERM -f "$pat" 2>/dev/null || true
done
sleep 1.5
for pat in "t3code-extensions/app/t3code" "/opt/T3 Code"; do
  pkill -KILL -f "$pat" 2>/dev/null || true
done

echo "==> 2. Uninstalling T3 Code Extensions (if installed)..."
if [ -f "$HOME/t3code-extensions/install.cjs" ] && [ -d "$APP_DIR" ] && command -v node >/dev/null 2>&1; then
  (cd "$HOME/t3code-extensions" && node install.cjs uninstall) || true
fi

# Clean up any remaining T3 Code Extensions files & AppArmor profile
if [ -f "$APPARMOR_PROFILE" ]; then
  echo "    Removing AppArmor profile $APPARMOR_PROFILE..."
  if command -v apparmor_parser >/dev/null 2>&1; then
    sudo apparmor_parser -R "$APPARMOR_PROFILE" 2>/dev/null || true
  fi
  sudo rm -f "$APPARMOR_PROFILE"
fi

rm -rf "$APP_DIR" "$XDG_CACHE_HOME/t3code-extensions" "$HOME/t3code-extensions"

echo "==> 3. Uninstalling official T3 Code / T3 Code (Beta) system packages (if installed)..."
if command -v dpkg >/dev/null 2>&1; then
  DEB_PKGS=$(dpkg-query -W -f='${Package}\n' '*t3code*' '*t3-code*' 2>/dev/null || true)
  if [ -n "$DEB_PKGS" ]; then
    echo "    Removing apt/deb packages: $DEB_PKGS"
    # shellcheck disable=SC2086
    sudo apt-get remove -y $DEB_PKGS || sudo dpkg -r $DEB_PKGS || true
  fi
fi

if command -v rpm >/dev/null 2>&1; then
  RPM_PKGS=$(rpm -qa '*t3code*' '*t3-code*' 2>/dev/null || true)
  if [ -n "$RPM_PKGS" ]; then
    echo "    Removing rpm packages: $RPM_PKGS"
    if command -v dnf >/dev/null 2>&1; then
      # shellcheck disable=SC2086
      sudo dnf remove -y $RPM_PKGS || true
    else
      # shellcheck disable=SC2086
      sudo rpm -e $RPM_PKGS || true
    fi
  fi
fi

if command -v pacman >/dev/null 2>&1; then
  PAC_PKGS=$(pacman -Qq 2>/dev/null | grep -iE '^t3-?code' || true)
  if [ -n "$PAC_PKGS" ]; then
    echo "    Removing pacman packages: $PAC_PKGS"
    # shellcheck disable=SC2086
    sudo pacman -Rns --noconfirm $PAC_PKGS || true
  fi
fi

for optdir in "/opt/T3 Code (Beta)" "/opt/T3 Code" "/opt/t3code"; do
  if [ -d "$optdir" ]; then
    echo "    Removing leftover directory: $optdir"
    sudo rm -rf "$optdir"
  fi
done

echo "==> 4. Cleaning up duplicate desktop launchers, icons, and CLI symlinks..."
rm -f \
  "$APP_MENU_DIR/t3code-extensions.desktop" \
  "$APP_MENU_DIR/com.t3tools.T3Code.desktop" \
  "$APP_MENU_DIR/t3-code.desktop" \
  "$APP_MENU_DIR/t3code.desktop" \
  "$XDG_DATA_HOME/icons/hicolor/256x256/apps/t3-code.png" \
  "$HOME/.local/bin/t3-code"

for sysdesk in /usr/share/applications/t3code*.desktop /usr/share/applications/t3-code*.desktop /usr/share/applications/com.t3tools.T3Code*.desktop; do
  if [ -f "$sysdesk" ]; then
    echo "    Removing system desktop entry: $sysdesk"
    sudo rm -f "$sysdesk"
  fi
done

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_MENU_DIR" 2>/dev/null || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f "$XDG_DATA_HOME/icons/hicolor" 2>/dev/null || true

echo ""
echo "Done! All T3 Code / T3 Code (Beta) / T3 Code Extensions apps have been cleanly uninstalled."
echo "Your threads, projects, settings, and extensions data in ~/.t3 were NOT deleted."
