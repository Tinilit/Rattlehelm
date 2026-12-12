#!/usr/bin/env python3
"""Compose the Skeleton Swordsman art and native motion captures."""

import argparse
from pathlib import Path
import sys

from PIL import Image, ImageFont, ImageOps

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "actors" / "ember_guard" / "review"))
from render_belt_review import INK, MUTED, TEXT, lab_frame, paper  # noqa: E402

ART = REPO / "actors" / "skeleton_swordsman" / "art"
FALCHION = REPO / "actors" / "ember_guard" / "art" / "arms" / "falchion.png"
LABEL = ImageFont.truetype(TEXT, 20)
NOTE = ImageFont.truetype(TEXT, 16)


def cutout(path, size):
    with Image.open(path) as source:
        paint = source.convert("RGBA")
        cut = paint.crop(paint.getbbox())
    return ImageOps.contain(cut, size, method=Image.Resampling.LANCZOS)


def modules(stills, output):
    board, draw = paper((1520, 906), "Skeleton Swordsman · modular artwork",
                        "The painted bone parts fit the shared Ember Guard rig and carry its stock falchion.")
    with Image.open(stills / "idle-right.png") as source:
        actor = source.convert("RGB").crop((285, 34, 490, 369))
    main = ImageOps.pad(actor, (435, 704), method=Image.Resampling.LANCZOS, color="#293340")
    board.paste(main, (27, 139))
    draw.text((28, 108), "Assembled rig", font=LABEL, fill=INK)
    cells = [
        ("Skull", ["head"]), ("Cervical bones", ["neck"]), ("Rib cage", ["torso"]), ("Pelvis", ["pelvis"]),
        ("Upper arms", ["near-upper-arm", "far-upper-arm"]), ("Forearms", ["near-forearm", "far-forearm"]),
        ("Femurs", ["near-thigh", "far-thigh"]), ("Lower legs and feet", ["near-lower-leg", "far-lower-leg"]),
        ("Closed hands", ["near-closed", "far-closed"]), ("Support hand", ["far-support"]),
        ("Palm, thumb and fingers", ["near-grip-palm", "near-grip-thumb", "near-grip-fingers"]),
        ("Shared falchion", [FALCHION]),
    ]
    for index, (label, pieces) in enumerate(cells):
        x, y = 486 + index % 4 * 253, 109 + index // 4 * 250
        draw.text((x, y), label, font=NOTE, fill=INK)
        tile = Image.new("RGB", (242, 217), "#293340")
        slot_width = tile.width // len(pieces)
        for slot, piece in enumerate(pieces):
            source = piece if isinstance(piece, Path) else ART / f"{piece}.png"
            paint = cutout(source, (slot_width - 10, 192))
            origin = (slot * slot_width + (slot_width - paint.width) // 2, (tile.height - paint.height) // 2)
            tile.paste(paint, origin, paint.getchannel("A"))
        board.paste(tile, (x, y + 28))
    board.save(output / "skeleton-modules.png", optimize=True)


def motions(stills, output):
    board, draw = paper((1578, 760), "Skeleton Swordsman · shared animation",
                        "Actual runtime poses with the same falchion, locomotion and damage reactions as Ember Guard")
    cases = [
        ("idle-right", "Combat idle"), ("idle-left", "Mirrored facing"), ("walk", "Walk"), ("run", "Run"),
        ("horizontal", "Horizontal slash"), ("overhead", "Overhead slash"), ("stagger", "Stagger"),
        ("knockdown", "Knockdown"), ("get-up", "Get up"), ("death", "Death"),
    ]
    for index, (key, label) in enumerate(cases):
        x, y = 27 + index % 5 * 310, 114 + index // 5 * 311
        draw.text((x, y), label, font=NOTE, fill=MUTED)
        bounds = (58, 16, 472, 374) if key in ("knockdown", "get-up", "death") else (190, 16, 604, 374)
        board.paste(lab_frame(stills / f"{key}.png", (298, 267), bounds), (x, y + 29))
    board.save(output / "skeleton-motion.png", optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stills", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    modules(args.stills, args.output)
    motions(args.stills, args.output)


if __name__ == "__main__":
    main()
