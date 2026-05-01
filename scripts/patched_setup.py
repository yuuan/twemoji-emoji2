#!/usr/bin/env python3
"""
Add Android EmojiCompat metadata to a Twemoji font, with a patch for FE0F.

Why this exists
---------------
googlefonts/emojicompat walks the font's GSUB ligature table to discover what
codepoint sequences ligate, then matches each activation sequence against the
EmojiCompat metadata's known emojis. The metadata uses MINIMALLY-qualified
sequences (no FE0F variation selector), but the Mozilla twemoji-colr pipeline
emits ligatures with FE0F INCLUDED. Without intervention every FE0F-containing
sequence (couple, kiss, keycap, heart on fire, ZWJ profession with FE0F, ...)
fails to match -- about 970 entries are silently dropped.

This script reuses upstream's logic verbatim, but tries the activation again
with FE0F codepoints stripped when the direct match misses. The diff against
upstream is intentionally small.
"""
import sys
from pathlib import Path

from emojicompat.compat_metadata import emoji_compat_metadata
from emojicompat.emojicompat import (
    PuaCheckResult,
    _check_bitmap_size,
    _definitely_not_emoji,
    _hash_of_font_without_compat_data,
    _require_bitmap_header_version_2,
    _setup_meta,
)
from emojicompat.flatbuffer import FlatbufferList
from emojicompat.util import bfs_base_table
from fontTools import ttLib
from fontTools.ttLib.tables import otTables as ot

FE0F = 0xFE0F


def _setup_pua_with_fe0f_strip(font, flat_list):
    """Mirror of emojicompat._setup_pua, with an FE0F-stripping fallback."""
    cmap_tables = [t for t in font["cmap"].tables if t.format == 12]
    if len({tuple(t.cmap.items()) for t in cmap_tables}) != 1:
        raise ValueError("All format 12 cmaps should be identical")
    cmap_table = cmap_tables[0]

    reverse_cmap = {
        k: v for k, v in cmap_table.cmap.items() if not _definitely_not_emoji(k)
    }
    if len(reverse_cmap) != len(set(reverse_cmap.values())):
        raise ValueError("Cmap not invertible (duplicate glyph names)")
    reverse_cmap = {v: k for k, v in reverse_cmap.items()}

    items_by_codepoints = {e.codepoints: e for e in flat_list.items}
    result = PuaCheckResult()
    matched_via_strip = 0

    def _update_pua_entry(entry, target_glyph):
        if entry.identifier not in cmap_table.cmap:
            result.added += 1
        elif cmap_table.cmap[entry.identifier] == target_glyph:
            result.correct += 1
        else:
            result.fixed += 1
        cmap_table.cmap[entry.identifier] = target_glyph
        items_by_codepoints.pop(entry.codepoints, None)

    for path in bfs_base_table(font["GSUB"].table, 'font["GSUB"]'):
        liga_subst = path[-1].value
        if not isinstance(liga_subst, ot.LigatureSubst):
            continue
        for start_glyph, ligatures in liga_subst.ligatures.items():
            for ligature in ligatures:
                try:
                    activation = tuple(
                        reverse_cmap[g] for g in [start_glyph] + ligature.Component
                    )
                except KeyError:
                    continue
                entry = items_by_codepoints.get(activation)
                if entry is None and FE0F in activation:
                    activation_min = tuple(c for c in activation if c != FE0F)
                    entry = items_by_codepoints.get(activation_min)
                    if entry is not None:
                        matched_via_strip += 1
                if entry is not None:
                    _update_pua_entry(entry, ligature.LigGlyph)

    for entry in [e for e in items_by_codepoints.values() if len(e.codepoints) == 1]:
        glyph = cmap_table.cmap.get(entry.codepoints[0])
        if glyph is not None:
            _update_pua_entry(entry, glyph)

    for cmap_table in cmap_tables[1:]:
        cmap_table.cmap = cmap_tables[0].cmap

    result.missing = len(items_by_codepoints)
    print(f"(matched via FE0F-strip fallback: {matched_via_strip})")
    return result


def main():
    if len(sys.argv) != 2:
        print("usage: patched_setup.py <font.ttf>", file=sys.stderr)
        sys.exit(2)

    font_path = Path(sys.argv[1])
    if not font_path.is_file():
        print(f"font not found: {font_path}", file=sys.stderr)
        sys.exit(1)

    font = ttLib.TTFont(font_path)

    flat_list = FlatbufferList.from_compat_entries(
        emoji_compat_metadata(),
        _hash_of_font_without_compat_data(font),
    )
    _setup_meta(font, flat_list)

    result = _setup_pua_with_fe0f_strip(font, flat_list)
    result.print()

    _require_bitmap_header_version_2(font, will_fix=True)
    _check_bitmap_size(flat_list)

    print(f"Saving {font_path}")
    font.save(font_path)


if __name__ == "__main__":
    main()
