#!/bin/bash
# Builds the Mac bundle for a release on this Mac (Apple silicon) and adds it to the GitHub pre-release.
# CI builds the Windows bundle and creates the release from the same tag; whichever comes first creates it.
#   scripts/release-mac.sh mcp-v1.0.0-rc.8
# It packs from a clean clone of the tag (never this working folder), runs `npm run release:check` there,
# and uploads only if everything passed.
set -euo pipefail
tag="${1:?usage: scripts/release-mac.sh mcp-v<version>}"
[ "$(uname -s)/$(uname -m)" = "Darwin/arm64" ] || { echo "needs an Apple-silicon Mac"; exit 1; }
here="$(cd "$(dirname "$0")/.." && pwd)"
repo="$(cd "$here" && gh repo view --json nameWithOwner --jq .nameWithOwner)"
git -C "$here" ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null || { echo "push the tag $tag first"; exit 1; }

work="$(mktemp -d -t dudeling-release)"
trap 'rm -rf "$work"' EXIT
git clone --quiet --depth 1 --branch "$tag" "https://github.com/$repo.git" "$work/src"
cd "$work/src"
version="$(node -p 'require("./package.json").version')"
[ "$tag" = "mcp-v$version" ] || { echo "tag $tag ≠ mcp-v$version"; exit 1; }

npm ci --no-audit --no-fund
# The models are pinned by models.lock.json: reuse this folder's copy, and let `npm run voice` check and fill it.
[ -d "$here/models" ] && cp -R "$here/models" models
npm run voice
npm run release:check

file=dudeling-darwin-arm64.mcpb
shasum -a 256 -c "$file.sha256"
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
  gh release upload "$tag" "$file" "$file.sha256" --repo "$repo" --clobber
else
  gh release create "$tag" "$file" "$file.sha256" --repo "$repo" --prerelease --latest=false \
    --title "Dudeling $version" --notes-file RELEASE_NOTES.md
fi
echo "$file is on the $tag release."
