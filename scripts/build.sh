#!/usr/bin/env bash
set -euo pipefail

# Pinned upstream commits for reproducibility.
TWEMOJI_COLR_REPO="https://github.com/win98se/twemoji-colr.git"
TWEMOJI_COLR_COMMIT="3e8996668dfcf9460965ebd131e168033de08e8c"  # branch: patch-15

EMOJICOMPAT_REPO="https://github.com/googlefonts/emojicompat.git"
EMOJICOMPAT_COMMIT="41b11dcba107e6c28313ab9bfee47da3b686f4d0"

# Pin font's `head.created` / `head.modified` timestamps for reproducibility.
# fontTools and FontForge honor SOURCE_DATE_EPOCH per the Reproducible Builds
# spec (https://reproducible-builds.org/specs/source-date-epoch/).
# Anchor: 2026-05-02 00:00:00 UTC = 1777334400.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-1777334400}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VENDOR="$ROOT/_vendor"
BUILD="$ROOT/build"

mkdir -p "$VENDOR" "$BUILD"

clone_at_commit() {
    local repo="$1" commit="$2" dest="$3"
    if [[ -d "$dest/.git" ]]; then
        echo "==> $dest already cloned; resetting to $commit"
        git -C "$dest" fetch --depth 1 origin "$commit"
        git -C "$dest" checkout --detach "$commit"
    else
        echo "==> Cloning $repo at $commit"
        git init -q "$dest"
        git -C "$dest" remote add origin "$repo"
        git -C "$dest" fetch --depth 1 origin "$commit"
        git -C "$dest" checkout --detach "$commit"
    fi
}

echo "==> Stage 1: Mozilla twemoji-colr pipeline"
clone_at_commit "$TWEMOJI_COLR_REPO" "$TWEMOJI_COLR_COMMIT" "$VENDOR/twemoji-colr"
(cd "$VENDOR/twemoji-colr" && npm install --no-audit --no-fund && make)

echo "==> Stage 2: googlefonts/emojicompat"
clone_at_commit "$EMOJICOMPAT_REPO" "$EMOJICOMPAT_COMMIT" "$VENDOR/emojicompat"
if [[ ! -d "$VENDOR/emojicompat/venv" ]]; then
    python3 -m venv "$VENDOR/emojicompat/venv"
    "$VENDOR/emojicompat/venv/bin/pip" install --quiet --upgrade pip
    "$VENDOR/emojicompat/venv/bin/pip" install --quiet "$VENDOR/emojicompat"
fi

echo "==> Stage 3: Apply FE0F-strip patched setup"
cp "$VENDOR/twemoji-colr/build/Twemoji Mozilla.ttf" "$BUILD/Twemoji.Mozilla.ttf"
"$VENDOR/emojicompat/venv/bin/python3" "$ROOT/scripts/patched_setup.py" "$BUILD/Twemoji.Mozilla.ttf"

echo "==> Done"
ls -la "$BUILD/Twemoji.Mozilla.ttf"
