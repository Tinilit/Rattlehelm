#!/usr/bin/env python3
"""Compose native Pass 05 captures into review images and chaptered clips."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

import matplotlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont

matplotlib.use("Agg")
import matplotlib.pyplot as plt


PAPER = "#f2ece1"
INK = "#312a27"
MUTED = "#665852"
NEAR = "#b24e37"
FAR = "#327e9e"
TITLE = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
TEXT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
SETS = {
    "ember_guard": "Ember Guard",
    "forest_scout": "Forest Scout",
    "crimson_mercenary": "Crimson Mercenary",
    "iron_wanderer": "Iron Wanderer",
    "desert_raider": "Desert Raider",
    "diagnostic": "Near/Far Diagnostic",
}
SIDES = {"near": "Main hand", "far": "Off hand"}


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def lab_frame(path, size, bounds=(175, 54, 585, 384)):
    with Image.open(path) as source:
        crop = source.convert("RGB").crop(bounds)
    crop.thumbnail(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", size, "#293340")
    canvas.paste(crop, ((size[0] - crop.width) // 2, (size[1] - crop.height) // 2))
    return canvas


def paper(size, title, subtitle):
    board = Image.new("RGB", size, PAPER)
    draw = ImageDraw.Draw(board)
    draw.text((30, 21), title, font=ImageFont.truetype(TITLE, 34), fill=INK)
    draw.text((32, 73), subtitle, font=ImageFont.truetype(TEXT, 17), fill=MUTED)
    return board, draw


def support(row):
    if row["near_planted"] and row["far_planted"]:
        return "Both soles"
    if row["near_planted"]:
        return "Near sole"
    if row["far_planted"]:
        return "Far sole"
    return "Flight"


def phase_sheet(current, destination):
    folder = current / "run-phases"
    trace = load(folder / "metrics.json")
    board, draw = paper((1608, 1138), "Run · sixteen phases", "Native fitted pose and skeleton, heel, toe and contact markers on the same floor projection")
    font = ImageFont.truetype(TEXT, 17)
    for index in range(16):
        col, row = index % 4, index // 4
        x, y = col * 394 + 25, row * 254 + 108
        sample = trace[index * 15]
        draw.text((x, y), f'{sample["phase"] * 100:5.2f}%   {support(sample)}', fill=INK, font=font)
        for offset, kind in ((0, "pose"), (191, "overlay")):
            board.paste(lab_frame(folder / f"{kind}-{index:02}.png", (187, 213), (225, 48, 505, 378)), (x + offset, y + 27))
    board.save(destination / "run-contact-sheet.png", optimize=True)


def trajectory_sheet(before, current, destination):
    traces = [load(directory / "run-phases" / "metrics.json") for directory in (before, current)]
    plt.rcParams.update({"font.size": 10, "text.color": INK, "axes.labelcolor": INK,
                         "xtick.color": MUTED, "ytick.color": MUTED, "axes.facecolor": PAPER})
    figure, axes = plt.subplots(2, 3, figsize=(13.2, 7.8), constrained_layout=True, facecolor=PAPER)
    figure.suptitle("Fitted run trajectories · e72f0c7 and the new cycle", x=0.027, ha="left", fontsize=18, weight="bold")
    for index, (trace, label) in enumerate(zip(traces, ["Before", "After"], strict=True)):
        phase = np.asarray([row["phase"] for row in trace])
        for col, (side, color) in enumerate((("near", NEAR), ("far", FAR))):
            axis = axes[index, col]
            knee, ankle, sole = (np.asarray([row[f"{side}_{field}"] for row in trace]) for field in ("knee", "ankle", "sole"))
            planted = np.asarray([row[f"{side}_planted"] for row in trace])
            axis.plot(knee[:, 0], -knee[:, 1], color=color, lw=2, label="Knee")
            axis.plot(ankle[:, 0], -ankle[:, 1], color=color, lw=1.7, linestyle="--", label="Ankle")
            axis.scatter(ankle[planted, 0], -ankle[planted, 1], s=7, color=INK, alpha=.55, label="Planted ankle")
            axis.scatter(sole[:, 0], -sole[:, 1], s=6, color=color, alpha=.33, label="Lowest outsole point")
            axis.scatter(ankle[::30, 0], -ankle[::30, 1], s=22, facecolors=PAPER, edgecolors=color, zorder=4)
            axis.set_title(f"{label} · {side} leg")
            axis.set(xlim=(-43, 43), ylim=(-1.5, 51), xlabel="Local x (game units)", ylabel="Height above floor (units)")
            axis.grid(alpha=.17)
            if index == 0 and col == 0:
                axis.legend(loc="upper right", fontsize=8)
        pelvis = np.asarray([row["pelvis"] for row in trace])
        axis = axes[index, 2]
        axis.plot(phase * 100, -pelvis[:, 1], color=INK, lw=2, label="Pelvis")
        for side, color, offset in (("near", NEAR, 50.7), ("far", FAR, 50.0)):
            mask = np.asarray([row[f"{side}_planted"] for row in trace])
            axis.fill_between(phase * 100, offset, offset + 0.37, where=mask, color=color, alpha=.85, label=f"{side.title()} contact")
        axis.set_title(f"{label} · pelvis and support")
        axis.set(xlim=(0, 100), ylim=(49.5, 62), xlabel="Normalized phase (%)", ylabel="Pelvis height (units)")
        axis.grid(alpha=.17)
        if index == 0:
            axis.legend(loc="upper right", fontsize=8)
    figure.savefig(destination / "run-trajectories.png", dpi=145, facecolor=PAPER)
    plt.close(figure)


def equipment_board(current, destination):
    board, draw = paper((1490, 804), "Six fitted leg sets", "Native guard and a matched running phase for each shared skeleton fit")
    label = ImageFont.truetype(TEXT, 20)
    detail = ImageFont.truetype(TEXT, 15)
    for index, (kit, name) in enumerate(SETS.items()):
        x, y = 28 + index % 3 * 486, 110 + index // 3 * 338
        folder = current / "equipment" / kit
        draw.text((x, y), name, fill=INK, font=label)
        for offset, file, tag in ((0, "guard.png", "Guard"), (238, "0024.png", "Run")):
            draw.text((x + offset, y + 29), tag, fill=MUTED, font=detail)
            board.paste(lab_frame(folder / file, (232, 261), (208, 37, 516, 378)), (x + offset, y + 53))
    board.save(destination / "leg-equipment.png", optimize=True)


def overhead_board(before, current, destination):
    board, draw = paper((1490, 1115), "Overhead Slash · grip depth", "Matched live rig frames. Early windup stays behind the head and the full grip draws in front when the cut starts.")
    label = ImageFont.truetype(TEXT, 20)
    note = ImageFont.truetype(TEXT, 16)
    captures = [load(directory / "overhead" / "metrics.json") for directory in (before, current)]
    times = [0, 2, 3]
    for case, (side, facing) in enumerate((("near", "right"), ("far", "right"), ("near", "left"), ("far", "left"))):
        x, y = 29 + case % 2 * 731, 108 + case // 2 * 499
        draw.text((x, y), f"{SIDES[side]} · facing {facing}", fill=INK, font=label)
        for row, (directory, entries) in enumerate(zip((before, current), captures, strict=True)):
            row_y = y + 34 + row * 220
            for col, index in enumerate(times):
                name = f"{side}-{facing}-{index:02}"
                entry = next(item for item in entries if item["file"] == name)
                layers = entry["layers"]
                tag = "Front" if layers[f"{side}_item"] > layers["head"] else "Behind"
                col_x = x + col * 238
                lead = "Before" if row == 0 else "After"
                draw.text((col_x, row_y), f'{lead}    {entry["time"]*1000:.0f} ms    {tag}', fill=MUTED, font=note)
                board.paste(lab_frame(directory / "overhead" / f"{name}.png", (232, 191), (198, 58, 527, 357)),
                            (col_x, row_y + 24))
    board.save(destination / "overhead-layer-fix.png", optimize=True)


def ffmpeg(arguments):
    subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-filter_complex_threads", "2", *arguments], check=True)


def encode(arguments, destination):
    ffmpeg([*arguments, "-an", "-r", "30", "-c:v", "libx264", "-preset", "fast", "-crf", "19", "-pix_fmt", "yuv420p",
            "-movflags", "+faststart", "-threads", "2", str(destination)])


def frames(folder):
    return ["-framerate", "30", "-start_number", "0", "-i", str(folder / "%04d.png")]


def text_filter(work, name, value, x, y, size):
    path = work / (name + ".txt")
    path.write_text(value, encoding="utf-8")
    return f"drawtext=fontfile={TEXT}:textfile={path}:fontsize={size}:fontcolor=0x312a27:x={x}:y={y}"


def run_videos(before, current, destination, work):
    inputs = frames(before / "run-travel") + frames(current / "run-travel")
    before_tag = text_filter(work, "run-before", "Before · e72f0c7", 28, 11, 20)
    after_tag = text_filter(work, "run-after", "After · polished run", 796, 11, 20)
    graph = f"[0:v][1:v]hstack=inputs=2:shortest=1,pad=1536:476:0:44:color=0xf2ece1,{before_tag},{after_tag}"
    encode([*inputs, "-filter_complex", graph], destination / "run-before-after.mp4")
    encode([*inputs, "-filter_complex", graph + ",setpts=4*PTS,fps=30"], destination / "run-before-after-slow.mp4")
    title = text_filter(work, "transitions", "Idle to Run  ·  Run to Walk  ·  Walk to Run  ·  Idle", 27, 11, 19)
    encode([*frames(current / "run-transitions"), "-vf", f"pad=768:476:0:44:color=0xf2ece1,{title}"],
           destination / "run-transitions.mp4")


def equipment_video(current, destination, work):
    inputs = []
    filters = []
    positions = []
    for index, (kit, name) in enumerate(SETS.items()):
        inputs.extend(frames(current / "equipment" / kit))
        title = text_filter(work, f"kit-{index}", name, 13, 8, 15)
        filters.append(f"[{index}:v]crop=368:342:182:40,scale=256:238,pad=256:270:0:32:color=0xf2ece1,{title}[k{index}]")
        positions.append(f"{index % 3 * 256}_{index // 3 * 270}")
    streams = "".join(f"[k{index}]" for index in range(len(SETS)))
    filters.append(f"{streams}xstack=inputs=6:layout={'|'.join(positions)}:shortest=1")
    encode([*inputs, "-filter_complex", ";".join(filters)], destination / "equipment-run.mp4")


def chaptered_clip(current, destination, work, name, chapters, yard=False):
    # Each chapter is encoded from consecutive native frames and gets a seek marker.
    filenames = []
    timing = 0
    metadata = [";FFMETADATA1"]
    width, height = (960, 540) if yard else (768, 432)
    for index, (directory, title) in enumerate(chapters):
        folder = current / directory
        count = len(list(folder.glob("[0-9][0-9][0-9][0-9].png")))
        assert count > 0, folder
        output = work / f"{name}-{index}.mp4"
        tag = text_filter(work, f"{name}-{index}", title, 24, 11, 19)
        encode([*frames(folder), "-vf", f"scale={width}:{height},pad={width}:{height + 42}:0:42:color=0xf2ece1,{tag}"], output)
        filenames.append(f"file '{output}'")
        metadata.extend(["[CHAPTER]", "TIMEBASE=1/30", f"START={timing}", f"END={timing + count}", f"title={title}"])
        timing += count
    cuts = work / f"{name}-cuts.txt"
    info = work / f"{name}-info.txt"
    cuts.write_text("\n".join(filenames) + "\n", encoding="utf-8")
    info.write_text("\n".join(metadata) + "\n", encoding="utf-8")
    ffmpeg(["-f", "concat", "-safe", "0", "-i", str(cuts), "-i", str(info), "-map", "0:v", "-map_metadata", "1",
            "-map_chapters", "1", "-c", "copy", "-movflags", "+faststart", str(destination / f"{name}.mp4")])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    before, current, destination = (path.resolve() for path in (args.before, args.current, args.output))
    destination.mkdir(parents=True, exist_ok=True)
    phase_sheet(current, destination)
    trajectory_sheet(before, current, destination)
    overhead_board(before, current, destination)
    equipment_board(current, destination)
    for image in ("equipment-stand.png", "equipment-interface.png", "training-yard.png"):
        shutil.copy2(current / image, destination / image)
    with TemporaryDirectory(prefix="rattlehelm-belt-review-") as temporary:
        work = Path(temporary)
        run_videos(before, current, destination, work)
        equipment_video(current, destination, work)
        chaptered_clip(current, destination, work, "combat-hands", [
            ("main-hand", "Main hand · falchion horizontal slash"),
            ("off-hand", "Off hand · dagger reverse slash"),
            ("dual-combo", "Mixed combo · falchion, dagger, falchion"),
        ])
        chaptered_clip(current, destination, work, "training-yard-gameplay", [
            ("yard-movement", "Movement · depth, diagonal run and walk"),
            ("yard-equipment", "Equipment · Forest Scout kit and off-hand dagger"),
            ("yard-combat", "Combat · each hand and a mixed combo against the guard"),
            ("yard-recovery", "Recovery · knockdown, get up, and Crimson Mercenary rekit"),
        ], yard=True)


if __name__ == "__main__":
    main()
