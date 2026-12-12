#!/usr/bin/env python3
"""Compose the Relaxed motion proof from matched live Godot frames."""

import argparse
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory

from PIL import Image, ImageFont, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "actors" / "ember_guard" / "review"))
from render_belt_review import INK, MUTED, TEXT, encode, ffmpeg, lab_frame, load, paper, support, text_filter  # noqa: E402

LABEL = ImageFont.truetype(TEXT, 20)
NOTE = ImageFont.truetype(TEXT, 15)
BODY = (165, 24, 609, 375)
DETAIL = (285, 108, 516, 283)
ITEMS = ("empty", "falchion", "dagger")
MOVEMENTS = ("idle", "walk", "run")
DUAL_CASES = {"dual-falchions": "Two falchions", "falchion-dagger": "Falchion and dagger",
              "dagger-falchion": "Dagger and falchion"}


def panel(board, folder, key, xy, size, source_rect=BODY):
    path = folder / f"{key}.png"
    board.paste(lab_frame(path, size, source_rect), xy)


def stance_sheet(before, after, output):
    board, draw = paper((1470, 1034), "Relaxed Stance · before and after",
                        "Native pose at the same time, on the same floor and camera. The off-hand slot is the far hand.")
    cases = (("falchion-empty", "Falchion in the main hand"), ("empty-falchion", "Falchion in the off hand"),
             ("falchion-dagger", "Falchion and dagger"))
    for row, (loadout, label) in enumerate(cases):
        y = 116 + row * 302
        draw.text((27, y), label, font=LABEL, fill=INK)
        for index, facing in enumerate(("right", "left")):
            for col, (root, version) in enumerate(((before, "Before"), (after, "After"))):
                x = 27 + (index * 2 + col) * 358
                draw.text((x, y + 32), f"{version} · facing {facing}", font=NOTE, fill=MUTED)
                panel(board, root / "coverage", f"{loadout}-{facing}-idle", (x, y + 56), (350, 228))
    board.save(output / "relaxed-stance-comparison.png", optimize=True)


def forearm_sheet(before, after, output):
    board, draw = paper((1196, 978), "Far arm and hilt · before and after",
                        "Matched native crops of the shoulder, forearm, wrist and far blade at the same camera scale")
    cases = (("empty-falchion-right-idle", "Idle · off-hand falchion · facing right"),
             ("empty-dagger-left-idle", "Idle · off-hand dagger · facing left"),
             ("falchion-dagger-right-walk", "Walk · falchion and dagger · facing right"))
    for row, (case, label) in enumerate(cases):
        y = 116 + row * 282
        draw.text((27, y), label, font=LABEL, fill=INK)
        for col, (root, version) in enumerate(((before, "Before"), (after, "After"))):
            x = 27 + col * 573
            draw.text((x, y + 32), version, font=NOTE, fill=MUTED)
            bounds = (240, 109, 471, 284) if "-left-" in case else DETAIL
            with Image.open(root / "coverage" / f"{case}.png") as source:
                crop = source.convert("RGB").crop(bounds)
            board.paste(ImageOps.pad(crop, (560, 222), method=Image.Resampling.LANCZOS, color="#293340"), (x, y + 52))
    board.save(output / "far-arm-closeups.png", optimize=True)


def loadout_sheet(after, output):
    board, draw = paper((1544, 1615), "Relaxed equipment coverage",
                        "All nine main-hand and off-hand combinations in Idle, Walk and Run, facing both directions")
    for group, facing in enumerate(("right", "left")):
        draw.text((170 + 684 * group, 111), f"Facing {facing}", font=LABEL, fill=INK)
        for col, movement in enumerate(MOVEMENTS):
            draw.text((170 + 684 * group + 226 * col, 139), movement.title(), font=NOTE, fill=MUTED)
    for idx, (near, far) in enumerate((a, b) for a in ITEMS for b in ITEMS):
        y = 164 + idx * 158
        draw.multiline_text((26, y + 37), f"{near.title()}\n{far.title()}", font=LABEL, fill=INK, spacing=6)
        for group, facing in enumerate(("right", "left")):
            for offset, movement in enumerate(MOVEMENTS):
                x = 170 + 684 * group + 226 * offset
                key = f"{near}-{far}-{facing}-{movement}"
                panel(board, after / "coverage", key, (x, y), (219, 151), (238, 25, 522, 371))
    board.save(output / "relaxed-loadouts.png", optimize=True)


def phase_sheet(before, after, output):
    board, draw = paper((1510, 1113), "Relaxed Run · full cycle",
                        "Sixteen matched phases on the live controller, with the falchion and dagger equipped")
    samples = load(after / "run-phases" / "metrics.json")
    for index in range(16):
        x, y = index % 4 * 369 + 23, index // 4 * 246 + 107
        key = f"run-{index:02d}"
        pose = samples[key]
        draw.text((x, y), f"{pose['phase'] * 100:5.1f}%   {support(pose)}", font=NOTE, fill=INK)
        for offset, root in enumerate((before, after)):
            px = x + offset * 182
            draw.text((px, y + 20), "Before" if offset == 0 else "After", font=NOTE, fill=MUTED)
            panel(board, root / "run-phases", key, (px, y + 41), (178, 196), (233, 25, 529, 371))
    board.save(output / "run-contact-sheet.png", optimize=True)


def sequence(folder, rate):
    return ["-framerate", str(rate), "-start_number", "0", "-i", str(folder / "%04d.png")]


def frame_count(folder):
    return len(list(folder.glob("[0-9][0-9][0-9][0-9].png")))


def join_chapters(clips, target, work):
    names = work / f"{target.stem}-segments.txt"
    metadata = work / f"{target.stem}-chapters.txt"
    descriptions = [";FFMETADATA1"]
    elapsed = 0
    for path, title, frames in clips:
        descriptions.extend(["[CHAPTER]", "TIMEBASE=1/30", f"START={elapsed}", f"END={elapsed + frames}", f"title={title}"])
        elapsed += frames
    names.write_text("\n".join(f"file '{path}'" for path, _, _ in clips) + "\n", encoding="utf-8")
    metadata.write_text("\n".join(descriptions) + "\n", encoding="utf-8")
    ffmpeg(["-f", "concat", "-safe", "0", "-i", str(names), "-i", str(metadata), "-map", "0:v", "-map_metadata", "1",
            "-map_chapters", "1", "-c", "copy", "-movflags", "+faststart", str(target)])


def motion_comparison(before, after, output, work, tempo):
    clips = []
    tag = "-slow" if tempo == 4 else ""
    for movement in MOVEMENTS:
        old, new = (root / movement for root in (before, after))
        count = frame_count(new)
        if count == 0 or count != frame_count(old):
            raise ValueError(f"Unmatched motion footage for {movement}")
        first = text_filter(work, f"{movement}-before", f"Before · cf1b33e · {movement.title()}", 24, 10, 21)
        second = text_filter(work, f"{movement}-after", f"After · Relaxed {movement.title()}", 540, 10, 21)
        image_filter = "crop=470:388:148:13,scale=514:424"
        graph = (f"[0:v]{image_filter}[a];[1:v]{image_filter}[b];[a][b]hstack=inputs=2:shortest=1,"
                 f"pad=1028:470:0:46:color=0xf2ece1,{first},{second},setpts={tempo}*PTS,fps=30")
        target = work / f"{movement}{tag}.mp4"
        encode([*sequence(old, 60), *sequence(new, 60), "-filter_complex", graph], target)
        clips.append((target, movement.title(), count * tempo // 2))
    join_chapters(clips, output / f"idle-walk-run{tag}.mp4", work)


def dual_clip(after, output, work):
    clips = []
    for slug, label in DUAL_CASES.items():
        for movement in ("walk", "run"):
            key = f"{slug}-{movement}"
            name = f"{label} · {movement.title()}"
            count = frame_count(after / key)
            if count == 0:
                raise ValueError(f"Missing native dual-wield motion for {key}")
            tag = text_filter(work, key, name, 24, 10, 21)
            graph = f"crop=532:402:109:15,pad=532:446:0:44:color=0xf2ece1,{tag},fps=30"
            target = work / f"{key}.mp4"
            encode([*sequence(after / key, 60), "-vf", graph], target)
            clips.append((target, name, count // 2))
    join_chapters(clips, output / "dual-wield-relaxed.mp4", work)


def transitions(after, output, work, tempo):
    timeline = ((0, "Relaxed Idle"), (60, "Idle to Walk"), (151, "Walk to Run"), (270, "Run to Idle"),
                (336, "Relaxed to Combat"), (414, "Combat to Relaxed"), (472, "Relaxed Run"), (555, "Run to Attack"))
    strokes = []
    for index, (start, title) in enumerate(timeline):
        end = timeline[index + 1][0] if index + 1 < len(timeline) else 680
        tag = text_filter(work, f"transition-{index}", title, 23, 10, 21)
        strokes.append(f"{tag}:enable='gte(t,{start / 120:g})*lt(t,{end / 120:g})'")
    graph = "crop=532:402:109:15,pad=532:446:0:44:color=0xf2ece1," + ",".join(strokes) + f",setpts={tempo}*PTS,fps=30"
    tag = "-slow" if tempo == 4 else ""
    encode([*sequence(after / "transitions", 60), "-vf", graph], output / f"stance-transitions{tag}.mp4")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    before, after, output = (path.resolve() for path in (args.before, args.after, args.output))
    output.mkdir(parents=True, exist_ok=True)
    stance_sheet(before, after, output)
    forearm_sheet(before, after, output)
    loadout_sheet(after, output)
    phase_sheet(before, after, output)
    shutil.copy2(after / "training-yard.png", output / "training-yard.png")
    with TemporaryDirectory(prefix="rattlehelm-relaxed-motion-") as tmp:
        work = Path(tmp)
        for tempo in (1, 4):
            motion_comparison(before, after, output, work, tempo)
            transitions(after, output, work, tempo)
        dual_clip(after, output, work)
        encode([*sequence(after / "training-yard", 30), "-vf", "scale=960:540"], output / "training-yard.mp4")


if __name__ == "__main__":
    main()
