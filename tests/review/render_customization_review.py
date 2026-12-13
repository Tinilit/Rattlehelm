#!/usr/bin/env python3
"""Compose Pass 06 native frames into the visual review package."""

import argparse
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory

import matplotlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "actors" / "ember_guard" / "review"))
from render_belt_review import (  # noqa: E402
    FAR, INK, MUTED, NEAR, PAPER, SETS, TEXT, encode, ffmpeg, frames, lab_frame, load, paper, support, text_filter,
)

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

HEADS = {"adventurer": "Adventurer", "veteran": "Veteran", "rogue": "Rogue"}
HAIRSTYLES = {"bald": "Bald", "ember_guard": "Ember Guard", "short_crop": "Short Crop", "swept_back": "Swept Back",
              "messy_adventurer": "Messy Adventurer", "mohawk": "Mohawk", "long_hair": "Long Hair"}
EXPRESSIONS = {"neutral": "Neutral", "effort": "Effort", "pain": "Pain", "closed": "Closed eyes"}
ITEMS = {"empty": "Empty", "falchion": "Falchion", "dagger": "Dagger"}
HANDS = {"near": "Main hand", "far": "Off hand"}
MOVES = {"horizontal": "Horizontal Slash", "reverse": "Reverse Slash", "overhead": "Overhead Slash", "thrust": "Thrust"}
CARD_FONT = ImageFont.truetype(TEXT, 20)
NOTE_FONT = ImageFont.truetype(TEXT, 16)
LAB_BODY = (172, 25, 568, 376)
LAB_HEAD = (266, 14, 472, 223)


def place(board, directory, filename, xy, size, source_rect):
    board.paste(lab_frame(directory / filename, size, source_rect), xy)


def head_sheets(current, destination):
    root = current / "appearance"
    board, draw = paper((1596, 798), "Heads and hairstyles", "Every hairstyle rendered on all three heads, with the same camera and shared neck registration")
    panel_width = 204
    for col, name in enumerate(HAIRSTYLES.values()):
        draw.text((131 + col * 206, 117), name, font=CARD_FONT, fill=INK)
    for row, (head, name) in enumerate(HEADS.items()):
        y = 149 + row * 211
        draw.text((20, y + 11), name, font=NOTE_FONT, fill=INK)
        for col, hair in enumerate(HAIRSTYLES):
            place(board, root, f"{head}-{hair}.png", (131 + col * 206, y), (panel_width, 193), LAB_HEAD)
    board.save(destination / "heads-and-hairstyles.png", optimize=True)

    board, draw = paper((1336, 830), "Facial expressions", "Neutral, effort, pain and closed eyes on each head with the same Long Hair attachment")
    for col, name in enumerate(EXPRESSIONS.values()):
        draw.text((165 + col * 286, 117), name, font=CARD_FONT, fill=INK)
    for row, (head, name) in enumerate(HEADS.items()):
        y = 153 + row * 224
        draw.text((31, y + 21), name, font=CARD_FONT, fill=INK)
        for col, expression in enumerate(EXPRESSIONS):
            place(board, root, f"{head}-expression-{expression}.png", (165 + col * 286, y), (277, 210), LAB_HEAD)
    board.save(destination / "expressions.png", optimize=True)

    colors = root / "colors.json"
    if colors.is_file():
        samples = load(colors)
        board, draw = paper((max(1000, 45 + len(samples) * 194), 358), "Hair colors", "The same head and hairstyle with the available hair colors")
        for col, (identifier, name) in enumerate(samples):
            x = 22 + col * 194
            draw.text((x, 120), name, font=CARD_FONT, fill=INK)
            place(board, root, f"color-{identifier}.png", (x, 148), (185, 186), LAB_HEAD)
        board.save(destination / "hair-colors.png", optimize=True)


def stance_sheet(before, current, destination):
    root = current / "stances"
    board, draw = paper((1494, 1100), "Combat and Relaxed stances", "All nine loadouts from the same camera. The earlier Combat stance is shown for reference at the bottom.")
    for row, (near, near_name) in enumerate(ITEMS.items()):
        for col, (far, far_name) in enumerate(ITEMS.items()):
            x, y = 26 + col * 490, 112 + row * 256
            draw.text((x, y), f"{near_name} / {far_name}", font=CARD_FONT, fill=INK)
            for offset, tag in enumerate(("combat", "relaxed")):
                col_x = x + 244 * offset
                draw.text((col_x, y + 25), tag.title(), font=NOTE_FONT, fill=MUTED)
                place(board, root, f"{tag}_{near}_{far}.png", (col_x, y + 47), (235, 198), LAB_BODY)
    draw.text((26, 891), "Combat reference · before", font=CARD_FONT, fill=INK)
    place(board, before / "combo-right", "0000.png", (26, 919), (220, 158), LAB_BODY)
    draw.text((278, 891), "Combat reference · after", font=CARD_FONT, fill=INK)
    place(board, root, "combat_falchion_dagger.png", (278, 919), (220, 158), LAB_BODY)
    board.save(destination / "stance-loadouts.png", optimize=True)


def uniform_crop(folder, key, samples, size):
    pose = samples[key]
    x, y = (float(coordinate) for coordinate in pose["pelvis"].strip("()").split(","))
    # Follow the skeleton's waist for floor and recovery poses while keeping the same magnification.
    bounds = (int(x) - 163, int(y) - 68, int(x) + 163, int(y) + 159)
    with Image.open(folder / f"{key}.png") as source:
        art = source.convert("RGBA").crop(bounds)
    canvas = Image.new("RGB", art.size, "#293340")
    floor = round(float(pose["floor_y"]) - bounds[1])
    draw = ImageDraw.Draw(canvas)
    if floor < canvas.height:
        draw.rectangle((0, max(0, floor), canvas.width, canvas.height), fill="#232d39")
        draw.line((0, floor, canvas.width, floor), fill="#687a88")
    canvas.paste(art, mask=art.getchannel("A"))
    return ImageOps.pad(canvas, size, method=Image.Resampling.LANCZOS, color="#293340")


def lower_body_sheets(root, destination):
    sources = [root / "before", root / "after"]
    traces = [load(source / "captures.json") for source in sources]
    board, draw = paper((1434, 769), "Complete lower-body sets · before and after",
                        "Guard and Run at matched pose times. The four kits follow the same hips, knees and soles.")
    for index, (kit, name) in enumerate(SETS.items()):
        x, y = 29 + index % 2 * 700, 110 + index // 2 * 317
        draw.text((x, y), name, font=CARD_FONT, fill=INK)
        for case, pose in enumerate(("guard", "run")):
            key = f"three_quarter-{pose}-{kit}"
            for version, (folder, entries) in enumerate(zip(sources, traces, strict=True)):
                px = x + (case * 2 + version) * 174
                draw.text((px, y + 36), f'{pose.title()} · {"before" if version == 0 else "after"}', font=NOTE_FONT, fill=MUTED)
                board.paste(uniform_crop(folder, key, entries, (168, 213)), (px, y + 62))
    board.save(destination / "lower-body-comparison.png", optimize=True)

    board, draw = paper((1028, 1175), "Waist fit through movement", "Actual fitted waist and leg art. The belt is hidden in the last row to show the uninterrupted cloth edge.")
    folder, entries = sources[1], traces[1]
    cases = (("three_quarter", "walk", "Walk"), ("profile", "wide", "Wide\nProfile"),
             ("three_quarter", "thrust", "Thrust"), ("profile", "knockdown", "Knockdown\nProfile"),
             ("three_quarter", "get_up", "Get Up"), ("three_quarter", "unbelted", "Without belt"))
    for col, name in enumerate(SETS.values()):
        draw.text((144 + col * 216, 115), name, font=NOTE_FONT, fill=INK)
    for row, (view, pose, label) in enumerate(cases):
        y = 145 + row * 169
        draw.text((25, y + 9), label, font=NOTE_FONT, fill=INK)
        for col, kit in enumerate(SETS):
            key = f"{view}-{pose}-{kit}"
            board.paste(uniform_crop(folder, key, entries, (211, 159)), (144 + col * 216, y))
    board.save(destination / "lower-body-motion.png", optimize=True)


def run_sheets(before, current, destination):
    folder = current / "diagnostic-phases"
    trace = load(folder / "metrics.json")
    board, draw = paper((1606, 1141), "Diagnostic run · sixteen phases", "Near leg in red and far leg in blue, with visible heel, toe and ground contact markers")
    for index in range(16):
        x, y = index % 4 * 394 + 24, index // 4 * 254 + 110
        sample = trace[index * 15]
        draw.text((x, y), f'{sample["phase"] * 100:5.2f}%   {support(sample)}', font=NOTE_FONT, fill=INK)
        for offset, kind in ((0, "pose"), (192, "overlay")):
            place(board, folder, f"{kind}-{index:02d}.png", (x + offset, y + 25), (188, 217), (225, 43, 523, 377))
    board.save(destination / "run-contact-sheet.png", optimize=True)

    plt.rcParams.update({"font.size": 10, "text.color": INK, "axes.labelcolor": INK, "xtick.color": MUTED,
                         "ytick.color": MUTED, "axes.facecolor": PAPER})
    fig, axes = plt.subplots(2, 3, figsize=(13, 7.5), constrained_layout=True, facecolor=PAPER)
    fig.suptitle("Fitted knees and boot contacts · before and after", x=.027, ha="left", fontsize=18, weight="bold")
    for index, (rows, label) in enumerate(((load(before / "diagnostic-phases" / "metrics.json"), "Before"), (trace, "After"))):
        phase = np.asarray([row["phase"] for row in rows])
        for col, (side, color) in enumerate((("near", NEAR), ("far", FAR))):
            axis = axes[index, col]
            for field, style, width in (("knee", "-", 2.0), ("heel", "--", 1.7), ("toe", ":", 1.8)):
                points = np.asarray([row[f"{side}_{field}"] for row in rows])
                axis.plot(points[:, 0], -points[:, 1], color=color, linestyle=style, lw=width, label=field.title())
            planted = [row[f"{side}_sole"] for row in rows if row[f"{side}_planted"]]
            axis.scatter([p[0] for p in planted], [-p[1] for p in planted], s=6, color=INK, alpha=.5, label="Support")
            axis.set(xlim=(-50, 50), ylim=(-2, 49), xlabel="Local x (game units)", ylabel="Height above floor (units)",
                     title=f"{label} · {side} leg")
            axis.grid(alpha=.18)
            if index == col == 0:
                axis.legend(loc="upper right", fontsize=8)
        pelvis_y = [-row["pelvis"][1] for row in rows]
        axis = axes[index, 2]
        axis.plot(phase * 100, pelvis_y, color=INK, lw=2, label="Pelvis")
        for side, color, y in (("near", NEAR, 50.5), ("far", FAR, 49.8)):
            axis.fill_between(phase * 100, y, y + .34, where=[row[f"{side}_planted"] for row in rows], color=color)
        axis.set(xlim=(0, 100), ylim=(49, 62), xlabel="Normalized phase (%)", ylabel="Height above floor (units)",
                 title=f"{label} · pelvis and support")
        axis.grid(alpha=.18)
    fig.savefig(destination / "run-trajectories.png", dpi=145, facecolor=PAPER)
    plt.close(fig)


def depth_sheet(before, current, destination):
    roots = [directory / "depth-run" for directory in (before, current)]
    traces = [load(root / "metrics.json") for root in roots]
    before_knee = np.asarray([row["far_knee"] for row in traces[0]])
    worst = int(np.linalg.norm(np.diff(before_knee, axis=0), axis=1)[20:-2].argmax()) + 21
    board, draw = paper((1492, 696), "Run toward the camera · late swing",
                        "Matched actual movement. Five consecutive 120 Hz poses show the far knee around the previous snap.")
    for version, (folder, rows) in enumerate(zip(roots, traces, strict=True)):
        y = 117 + 282 * version
        draw.text((28, y), "Before" if version == 0 else "After", font=CARD_FONT, fill=INK)
        for col, frame in enumerate(range(worst - 2, worst + 3)):
            x = 28 + col * 289
            amount = float(np.linalg.norm(np.asarray(rows[frame]["far_knee"]) - rows[frame - 1]["far_knee"]))
            draw.text((x, y + 30), f'{rows[frame]["phase"] * 100:.1f}% · far knee Δ {amount:.2f} units', font=NOTE_FONT, fill=MUTED)
            place(board, folder, f"{frame:04d}.png", (x, y + 55), (282, 209), (209, 44, 525, 383))
    board.save(destination / "run-depth-contacts.png", optimize=True)


def hand_crop(frame, size=(138, 118)):
    grip, wrist = frame["grip"], frame["wrist"]
    elbow_side = [wrist[0] + (wrist[0] - grip[0]) * 0.4, wrist[1] + (wrist[1] - grip[1]) * 0.4]
    cx, cy = [round((a + b) / 2) for a, b in zip(grip, elbow_side, strict=True)]
    return cx - size[0] // 2, cy - size[1] // 2, cx + size[0] // 2, cy + size[1] // 2


def depth_layer(frame):
    z = frame["layers"]
    item = f'{frame["side"]}_item'
    return "Front" if z[item] > z["head"] else "Behind"


def overhead_and_reach(before, current, destination):
    roots = [directory / "grips" for directory in (before, current)]
    traces = [{entry["file"]: entry for entry in load(root / "metrics.json")} for root in roots]
    board, draw = paper((1482, 1152), "Overhead Slash · before and after", "Matched windup, crossing and cut frames by hand. Grip depth is read from the live rig.")
    for case, (side, facing, weapon) in enumerate((("near", "right", "falchion"), ("far", "left", "falchion"),
                                                   ("near", "left", "dagger"), ("far", "right", "dagger"))):
        x, y = 28 + case % 2 * 731, 110 + case // 2 * 507
        draw.text((x, y), f"{ITEMS[weapon]} · {HANDS[side]} · facing {facing}", font=CARD_FONT, fill=INK)
        for row, (root, samples) in enumerate(zip(roots, traces, strict=True)):
            for col, phase in enumerate((2, 4, 6)):
                key = f"overhead-{weapon}-{side}-{facing}-{phase:02d}"
                sample = samples[key]
                px, py = x + col * 238, y + 32 + row * 230
                stamp = f'{"Before" if row == 0 else "After"} · {sample["phase"] * 100:.1f}% · {depth_layer(sample)}'
                draw.text((px, py), stamp, font=NOTE_FONT, fill=MUTED)
                place(board, root, key + ".png", (px, py + 25), (232, 191), (189, 12, 551, 373))
    board.save(destination / "overhead-grip-comparison.png", optimize=True)

    board, draw = paper((1460, 960), "Hand and hilt · enlarged", "Matched frames from the live rig, centered at the active wrist and grip. The outer columns show attack context.")
    cases = (("horizontal", "falchion", "near", "right", 5), ("reverse", "dagger", "far", "left", 6),
             ("overhead", "falchion", "near", "right", 4), ("overhead", "dagger", "far", "left", 5),
             ("thrust", "falchion", "far", "right", 5), ("thrust", "dagger", "near", "left", 5))
    for index, (move, weapon, side, facing, phase) in enumerate(cases):
        x, y = 24 + index % 2 * 724, 114 + index // 2 * 280
        key = f"{move}-{weapon}-{side}-{facing}-{phase:02d}"
        draw.text((x, y), f"{MOVES[move]} · {ITEMS[weapon]} · {HANDS[side]}", font=CARD_FONT, fill=INK)
        for row, (root, samples) in enumerate(zip(roots, traces, strict=True)):
            sample = samples[key]
            col_x = x + row * 351
            draw.text((col_x, y + 31), f'{"Before" if row == 0 else "After"} · {sample["phase"] * 100:.1f}%', font=NOTE_FONT, fill=MUTED)
            bounds = hand_crop(sample, (107, 105))
            with Image.open(root / f"{key}.png") as source:
                enlarged = source.convert("RGB").crop(bounds).resize((180, 177), Image.Resampling.LANCZOS)
            place(board, root, f"{key}.png", (col_x, y + 58), (157, 177), LAB_BODY)
            board.paste(enlarged, (col_x + 162, y + 58))
    board.save(destination / "grip-closeups.png", optimize=True)


def combo_sheet(before, current, destination):
    board, draw = paper((1483, 1039), "Mixed combos · before and after", "Matched strike phases, both equipment arrangements. Each chain begins with the main hand and alternates.")
    for case, facing in enumerate(("right", "left")):
        y = 117 + case * 454
        labels = "Falchion / dagger" if facing == "right" else "Dagger / falchion"
        draw.text((28, y), f"{labels} · facing {facing}", font=CARD_FONT, fill=INK)
        for row, directory in enumerate((before, current)):
            folder = directory / f"combo-{facing}"
            samples = load(folder / "metrics.json")["samples"]
            for col, move in enumerate(("horizontal", "reverse", "overhead")):
                sample = min((s for s in samples if s["move"] == move), key=lambda s: abs(s["phase"] - (.42 if move == "overhead" else .46)))
                x, py = 27 + col * 485, y + 32 + row * 199
                label = f'{"Before" if row == 0 else "After"} · {MOVES[move]} · {ITEMS[sample["weapon"]]}'
                draw.text((x, py), label, font=NOTE_FONT, fill=MUTED)
                place(board, folder, f'{sample["frame"]:04d}.png', (x, py + 23), (471, 172), LAB_BODY)
    board.save(destination / "dual-wield-comparison.png", optimize=True)


def run_videos(before, current, destination, work):
    sources = []
    for directory in (before, current):
        sources.extend(["-framerate", "120", "-start_number", "0", "-i", str(directory / "depth-run" / "%04d.png")])
    old = text_filter(work, "run-before", "Before · 6aa07723", 27, 11, 20)
    new = text_filter(work, "run-after", "After · run toward the camera", 794, 11, 20)
    graph = f"[0:v][1:v]hstack=inputs=2:shortest=1,pad=1536:476:0:44:color=0xf2ece1,{old},{new}"
    for suffix, tempo in (("", ",fps=30"), ("-slow", ",setpts=4*PTS,fps=30")):
        encode([*sources, "-filter_complex", graph + tempo], destination / f"run-before-after{suffix}.mp4")


def chaptered_video(current, destination, work, name, chapters, tempo):
    title_path = work / f"{name}-chapters.txt"
    segments = work / f"{name}-segments.txt"
    metadata = [";FFMETADATA1"]
    files = []
    frame_time = 0
    suffix = "-slow" if tempo == 4 else ""
    for index, (directory, title) in enumerate(chapters):
        source = current / directory
        count = len(list(source.glob("[0-9][0-9][0-9][0-9].png")))
        if count == 0:
            raise ValueError(f"Missing native frames: {source}")
        path = work / f"{name}-{index:02d}.mp4"
        tag = text_filter(work, name + str(index), title, 24, 10, 20)
        transform = f"pad=768:476:0:44:color=0xf2ece1,{tag}"
        if tempo == 4:
            transform += ",setpts=4*PTS,fps=30"
        encode([*frames(source), "-vf", transform], path)
        files.append(f"file '{path}'")
        metadata.extend(["[CHAPTER]", "TIMEBASE=1/30", f"START={frame_time}", f"END={frame_time + count * tempo}", f"title={title}"])
        frame_time += count * tempo
    segments.write_text("\n".join(files) + "\n", encoding="utf-8")
    title_path.write_text("\n".join(metadata) + "\n", encoding="utf-8")
    ffmpeg(["-f", "concat", "-safe", "0", "-i", str(segments), "-i", str(title_path), "-map", "0:v", "-map_metadata", "1",
            "-map_chapters", "1", "-c", "copy", "-movflags", "+faststart", str(destination / f"{name}{suffix}.mp4")])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("pelvis", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    before, current, destination = (path.resolve() for path in (args.before, args.current, args.output))
    destination.mkdir(parents=True, exist_ok=True)
    head_sheets(current, destination)
    lower_body_sheets(args.pelvis.resolve(), destination)
    stance_sheet(before, current, destination)
    run_sheets(before, current, destination)
    depth_sheet(before, current, destination)
    overhead_and_reach(before, current, destination)
    combo_sheet(before, current, destination)
    shutil.copy2(current / "workshop" / "interface.png", destination / "workshop.png")
    if (current / "workshop" / "off-hand-preview.png").is_file():
        shutil.copy2(current / "workshop" / "off-hand-preview.png", destination / "workshop-offhand.png")
    stance_chapters = [("relaxed-movement", "Relaxed · idle, walk, run and settle"),
                       ("stance-transition", "Relaxed to Combat to Relaxed · attack from rest")]
    combat_chapters = []
    for weapon in ("falchion", "dagger"):
        for move, side in (("horizontal", "near"), ("reverse", "far"), ("overhead", "near"), ("overhead", "far"), ("thrust", "far")):
            combat_chapters.append((f"attack-{weapon}-{move}-{side}", f"{ITEMS[weapon]} · {MOVES[move]} · {HANDS[side]}"))
    combat_chapters.extend([("combo-right", "Mixed combo · Falchion, Dagger, Falchion"),
                            ("combo-left", "Mixed combo · Dagger, Falchion, Dagger")])
    with TemporaryDirectory(prefix="rattlehelm-customization-review-") as temporary:
        work = Path(temporary)
        run_videos(before, current, destination, work)
        for tempo in (1, 4):
            chaptered_video(current, destination, work, "stance-transition", stance_chapters, tempo)
            chaptered_video(current, destination, work, "weapon-attacks", combat_chapters, tempo)


if __name__ == "__main__":
    main()
