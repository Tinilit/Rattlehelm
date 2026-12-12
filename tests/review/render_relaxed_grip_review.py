#!/usr/bin/env python3
"""Compose matched native Relaxed poses and their measured arm overlays."""

import argparse
from math import atan2, degrees, dist
from pathlib import Path
import shutil
import sys

from PIL import Image, ImageDraw, ImageFont, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "actors" / "ember_guard" / "review"))
from render_belt_review import INK, MUTED, TEXT, lab_frame, load, paper  # noqa: E402

LABEL = ImageFont.truetype(TEXT, 20)
NOTE = ImageFont.truetype(TEXT, 16)
BONE = "#72d2e3"
WRIST = "#efab75"
GRIP = "#a7ee9b"
BLADE = "#e8dbb8"
BODY = (160, 31, 580, 380)


def image_path(folder, key):
    return folder / f"{key}.png"


def stance_sheet(roots, output):
    board, draw = paper((1536, 1034), "Relaxed carry · before and after",
                        "Matched camera and loadouts. The main hand stays the same when the character turns.")
    for row, (loadout, label) in enumerate((("falchion-empty", "Main falchion · off hand empty"),
                                             ("falchion-dagger", "Main falchion · off-hand dagger"),
                                             ("dagger-falchion", "Main dagger · off-hand falchion"))):
        y = 118 + row * 302
        draw.text((28, y), label, font=LABEL, fill=INK)
        for pair, facing in enumerate(("right", "left")):
            for col, (folder, version) in enumerate(zip(roots, ("Before", "After"), strict=True)):
                x = 28 + (pair * 2 + col) * 373
                draw.text((x, y + 34), f"{version} · facing {facing}", font=NOTE, fill=MUTED)
                frame = lab_frame(image_path(folder, f"{loadout}-{facing}-idle"), (361, 230), BODY)
                board.paste(frame, (x, y + 58))
    board.save(output / "relaxed-stance-comparison.png", optimize=True)


def grip_crop(path, hand, with_overlay):
    wrist, elbow = hand["wrist"], hand["elbow"]
    grip = hand["grip"]
    center = [round((a + 2 * b + c) / 4) for a, b, c in zip(elbow, wrist, grip, strict=True)]
    bounds = (center[0] - 74, center[1] - 58, center[0] + 74, center[1] + 58)
    with Image.open(path) as source:
        crop = source.convert("RGB").crop(bounds).resize((306, 240), Image.Resampling.LANCZOS)
    if with_overlay:
        draw = ImageDraw.Draw(crop)

        def locate(point):
            return ((point[0] - bounds[0]) * crop.width / (bounds[2] - bounds[0]),
                    (point[1] - bounds[1]) * crop.height / (bounds[3] - bounds[1]))

        line = [locate(point) for point in (hand["shoulder"], elbow, wrist, grip)]
        draw.line(line, fill="#192631", width=5, joint="curve")
        draw.line(line, fill=BONE, width=2, joint="curve")
        for point, color, radius in ((line[1], BONE, 4), (line[2], WRIST, 5)):
            x, y = point
            draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color, outline="#192631", width=1)
        start, end = [locate(point) for point in hand["weapon"]["blade"]]
        draw.line((start, end), fill=BLADE, width=2)
        px, py = locate(hand["weapon"]["socket"])
        draw.polygon(((px, py - 7), (px + 7, py), (px, py + 7), (px - 7, py)), fill=GRIP, outline="#192631")
        sx, sy = locate(hand["weapon"]["item_origin"])
        draw.ellipse((sx - 3, sy - 3, sx + 3, sy + 3), outline="#192631", width=1)
    return ImageOps.pad(crop, (344, 240), color="#293340")


def blade_angle(hand, facing):
    root, tip = hand["weapon"]["blade"]
    x, y = facing * (tip[0] - root[0]), tip[1] - root[1]
    pitch = degrees(atan2(abs(y), abs(x)))
    return f"{pitch:.1f}° {'down' if y >= 0 else 'up'} {'forward' if x >= 0 else 'rearward'}"


def grip_sheet(roots, output):
    traces = [load(root / "metrics.json") for root in roots]
    board, draw = paper((1472, 762), "Anatomical grips · before and after",
                        "Cyan arm axis · orange wrist · green grip and item origin · cream blade axis")
    for row, (side, label) in enumerate((("near", "Main hand · anatomical right · falchion"),
                                          ("far", "Off hand · anatomical left · dagger"))):
        y = 122 + row * 316
        draw.text((28, y), label, font=LABEL, fill=INK)
        for index, (root, trace) in enumerate(zip(roots, traces, strict=True)):
            key = "falchion-dagger-left-idle"
            pose = trace[key]
            hand = pose["hands"][side]
            version = "Before" if index == 0 else "After"
            x = 28 + index * 720
            elbow, wrist = hand["elbow"], hand["wrist"]
            forearm = degrees(atan2(abs(wrist[0] - elbow[0]), wrist[1] - elbow[1]))
            text = (f"{version} · wrist bend {abs(hand['wrist_angle']):.1f}° · forearm {forearm:.1f}° off vertical"
                    f" · blade {blade_angle(hand, pose['facing'])}")
            draw.text((x, y + 33), text, font=NOTE, fill=MUTED)
            for col, overlay in enumerate((False, True)):
                board.paste(grip_crop(image_path(root, key), hand, overlay), (x + col * 350, y + 56))
    board.save(output / "relaxed-grip-closeups.png", optimize=True)


def movement_sheet(roots, output):
    board, draw = paper((1536, 745), "Relaxed carry through movement",
                        "The same mixed loadout in matched live Walk and Run poses, with no debug marks.")
    for row, (motion, phase) in enumerate((("walk", 0), ("run", 1))):
        y = 118 + row * 305
        draw.text((28, y), motion.title(), font=LABEL, fill=INK)
        for pair, facing in enumerate(("right", "left")):
            for col, (root, version) in enumerate(zip(roots, ("Before", "After"), strict=True)):
                x = 28 + (pair * 2 + col) * 373
                draw.text((x, y + 34), f"{version} · facing {facing}", font=NOTE, fill=MUTED)
                key = f"falchion-dagger-{facing}-{motion}-{phase}"
                board.paste(lab_frame(image_path(root, key), (361, 224), BODY), (x, y + 59))
    board.save(output / "relaxed-movement-comparison.png", optimize=True)


def far_arm_sheet(old, current, output):
    board, draw = paper((780, 978), "Far arm · thigh occlusion",
                        "The same carry pose immediately before and after the thigh-layer correction")
    cases = (("empty-falchion-left-idle", "Idle · falchion in the off hand · facing left"),
             ("falchion-dagger-right-idle", "Idle · dagger in the off hand · facing right"),
             ("falchion-dagger-left-run-1", "Run · dagger in the off hand · facing left"))
    for row, (key, label) in enumerate(cases):
        y = 111 + row * 285
        draw.text((28, y), label, font=LABEL, fill=INK)
        for col, (folder, version) in enumerate(((old, "Before layer correction"), (current, "After layer correction"))):
            x = 28 + col * 368
            draw.text((x, y + 30), version, font=NOTE, fill=MUTED)
            with Image.open(image_path(folder, key)) as source:
                art = source.convert("RGB").crop((272, 126, 468, 280))
            panel = ImageOps.pad(art, (354, 220), method=Image.Resampling.LANCZOS, color="#293340")
            board.paste(panel, (x, y + 52))
    board.save(output / "relaxed-far-arm-order.png", optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--before-layers", type=Path, help="Capture made with the earlier arm-layer order")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    roots = [source.resolve() / "poses" for source in (args.before, args.after)]
    models = [load(root / "metrics.json") for root in roots]
    if models[0].keys() != models[1].keys():
        raise ValueError("Before and after must contain matching pose cases")
    arms = [hand for pose in models[1].values() for hand in pose["hands"].values() if hand["weapon"]]
    max_mount_gap = max(dist(hand["weapon"]["socket"], hand["weapon"]["item_origin"]) for hand in arms)
    print(f"{len(models[1])} matched poses; max painted item-origin error {max_mount_gap:.6f} screenshot pixels")
    stance_sheet(roots, output)
    grip_sheet(roots, output)
    movement_sheet(roots, output)
    shutil.copy2(args.after / "training-yard.png", output / "training-yard.png")
    if args.before_layers:
        far_arm_sheet(args.before_layers / "poses", roots[1], output)


if __name__ == "__main__":
    main()
