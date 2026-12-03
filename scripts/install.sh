#!/bin/sh
# Installs Dudeling in Claude Desktop on an Apple-silicon Mac:
#   curl -fsSL https://raw.githubusercontent.com/EASHVI-INFOTECH/dudeling-claude/main/scripts/install.sh | sh
# It downloads the latest release's bundle, checks it against the release's checksum, and opens it, which is the
# same as double-clicking it: Claude Desktop then asks you to install it. Run it again to update.
# DUDELING_DOWNLOAD_ONLY=1 stops before opening the file.
set -eu

main() {
  repo="EASHVI-INFOTECH/dudeling-claude"
  file="dudeling-darwin-arm64.mcpb"
  base="https://github.com/$repo/releases/latest/download"

  fail() { printf 'Dudeling: %s\n' "$1" >&2; exit 1; }

  [ "$(uname -s)" = "Darwin" ] || fail "this command is for a Mac. On Windows, see https://github.com/$repo#install"
  # hw.optional.arm64 is 1 on Apple silicon even when this shell runs under Rosetta.
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ] || fail "needs a Mac with Apple silicon (M1 or later)."

  # Look for Claude Desktop before downloading ~300 MB that nothing could open.
  if [ "${DUDELING_DOWNLOAD_ONLY:-}" != "1" ] && [ ! -d /Applications/Claude.app ] && [ ! -d "$HOME/Applications/Claude.app" ] &&
    [ -z "$(mdfind "kMDItemCFBundleIdentifier == 'com.anthropic.claudefordesktop'" 2>/dev/null | head -n 1)" ]; then
    fail "Claude Desktop isn't installed. Get it from https://claude.ai/download, open it once, then run this again."
  fi

  dir="$(mktemp -d -t dudeling)" # left in place: Claude Desktop reads the file after this script ends
  printf 'Downloading Dudeling...\n'
  curl -fL --progress-bar -o "$dir/$file" "$base/$file" || fail "couldn't download $base/$file"
  curl -fsSL -o "$dir/$file.sha256" "$base/$file.sha256" || fail "couldn't download the checksum"
  (cd "$dir" && shasum -a 256 -c "$file.sha256" >/dev/null 2>&1) ||
    fail "the download doesn't match its checksum. Nothing was installed; try again."

  if [ "${DUDELING_DOWNLOAD_ONLY:-}" = "1" ]; then
    printf 'Downloaded and checked: %s\n' "$dir/$file"
    return
  fi
  open "$dir/$file" 2>/dev/null ||
    fail "couldn't open the file in Claude Desktop. Install Claude Desktop from https://claude.ai/download, then run this again."
  printf 'Claude Desktop is opening Dudeling: click Install.\n'
  printf 'Then ask Claude for a lesson, and choose "Always allow" when it asks to use Dudeling.\n'
}

main "$@" # last line, so a download cut short runs nothing
