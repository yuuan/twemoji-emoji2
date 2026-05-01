#!/usr/bin/env bash
set -euo pipefail

FONT="${1:-build/Twemoji.Mozilla.ttf}"

if [[ ! -f "$FONT" ]]; then
    echo "font not found: $FONT" >&2
    exit 1
fi

# Sample sequences. Each must shape to exactly one glyph.
SAMPLES=(
    "couple m-m FE0F|1F468,200D,2764,FE0F,200D,1F468"
    "kiss m-m FE0F|1F468,200D,2764,FE0F,200D,1F48B,200D,1F468"
    "family m-w-g-b|1F468,200D,1F469,200D,1F467,200D,1F466"
    "keycap 1 FE0F|0031,FE0F,20E3"
    "keycap # FE0F|0023,FE0F,20E3"
    "heart on fire FE0F|2764,FE0F,200D,1F525"
    "running woman LST FE0F|1F3C3,1F3FB,200D,2640,FE0F"
    "person feeding baby|1F9D1,200D,1F37C"
    "brown mushroom U15.1|1F344,200D,1F7EB"
    "flag JP|1F1EF,1F1F5"
    "speaking head FE0F|1F5E3,FE0F"
    "grinning|1F600"
)

failed=0
for sample in "${SAMPLES[@]}"; do
    label="${sample%%|*}"
    cps="${sample##*|}"
    out="$(hb-shape "$FONT" -u "$cps" 2>&1)"
    glyphs="$(echo "$out" | tr -d '[]' | tr '|' '\n' | wc -l)"
    if [[ "$glyphs" -eq 1 ]]; then
        printf "  ok    %-32s -> %s\n" "$label" "$out"
    else
        printf "  FAIL  %-32s -> %s\n" "$label" "$out"
        failed=$((failed + 1))
    fi
done

if [[ "$failed" -gt 0 ]]; then
    echo "verify failed: $failed sample(s) did not shape to a single glyph" >&2
    exit 1
fi

echo "verify ok: ${#SAMPLES[@]}/${#SAMPLES[@]} samples shape to a single glyph"
