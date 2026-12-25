#!/usr/bin/env bash
set -euo pipefail

usage="usage: package-smoke.sh PACKAGE_PATH EXPECTED_VERSION"
package=${1:?"$usage"}
expected_version=${2:?"$usage"}
app="$package/lib/claude-desktop/claude-desktop"
app_asar="$package/lib/claude-desktop/resources/app.asar"
desktop="$package/share/applications/com.anthropic.Claude.desktop"
virtiofsd="$package/lib/claude-desktop/resources/virtiofsd"
chrome_native_host="$package/lib/claude-desktop/resources/chrome-native-host"
github_mcp="$package/lib/claude-desktop/resources/app.asar.unpacked/resources/github-mcp/github-mcp-server"
search_provider="$package/share/dbus-1/services/com.anthropic.Claude.SearchProvider.service"

test -x "$package/bin/claude-desktop"
grep -Fq '/run/wrappers/bin/__chromium-suid-sandbox' "$package/bin/claude-desktop"
grep -aFq -- '-xdg-open/bin' "$package/lib/claude-desktop/.claude-desktop-wrapped"
test -x "$app"
test -x "$virtiofsd"
test -x "$chrome_native_host"
test -x "$github_mcp"
test ! -e "$package/lib/claude-desktop/chrome-sandbox"
test -f "$app_asar"
test -f "$desktop"
test -f "$search_provider"
find "$package/share/icons" -type f -iname '*claude*' -print -quit | grep -q .

grep -Fq "Exec=$package/bin/claude-desktop" "$desktop"
grep -Fqx "Icon=$package/share/icons/hicolor/256x256/apps/claude-desktop.png" "$desktop"
if grep -q '^Exec=claude-desktop' "$desktop"; then
  exit 1
fi
desktop-file-validate "$desktop"
grep -aFq 'process.env.CLAUDE_NIX_FIRMWARE' "$app_asar"
grep -aFq 'process.env.CLAUDE_NIX_VIRTIOFSD' "$app_asar"
grep -Fq "Exec=/nix/store/" "$search_provider"
grep -Fq "$package/lib/claude-desktop/resources/gnome-search-provider/searchProvider.js" "$search_provider"
search_provider_js="$package/lib/claude-desktop/resources/gnome-search-provider/searchProvider.js"
grep -Fq "\"$package/bin/claude-desktop\"" "$search_provider_js"
grep -Fq "\"$package/share/icons/hicolor/256x256/apps/claude-desktop.png\"" "$search_provider_js"

for binary in "$app" "$virtiofsd" "$chrome_native_host"; do
  interpreter=$(patchelf --print-interpreter "$binary")
  [[ $interpreter == /nix/store/*/lib/ld-linux-x86-64.so.2 ]]
done

# chrome-native-host only links glibc, so it needs no Nix RPATH.
for binary in "$app" "$virtiofsd"; do
  patchelf --print-rpath "$binary" | grep -q /nix/store/
done

test_home=$(mktemp -d)
mkdir -p "$test_home/share/applications"
cat > "$test_home/share/applications/com.anthropic.Claude.desktop" <<'EOF'
[Desktop Entry]
Name=Stale Claude Desktop launcher
Exec=/nix/store/removed-claude-desktop/bin/claude-desktop
EOF
HOME="$test_home" XDG_DATA_HOME="$test_home/share" \
  "$package/bin/claude-desktop" --no-sandbox --version | grep -Fq "$expected_version"
test -L "$test_home/share/applications/com.anthropic.Claude.desktop"
test "$(readlink -f "$test_home/share/applications/com.anthropic.Claude.desktop")" = "$desktop"
grep -Fqx 'x-scheme-handler/claude=com.anthropic.Claude.desktop;' \
  "$test_home/share/applications/mimeinfo.cache"
