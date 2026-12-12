#!/usr/bin/env python3
"""Package the native pass-03 capture folders as grouped MP4 review tracks."""

import argparse
import json
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


FPS = 30
FRAME_SIZE = (768, 432)
HEADER = 66
INK = "#372822"
PAPER = "#f3ebe0"
ROOT = Path(__file__).resolve().parents[3]
FONT = ROOT / "ui/fonts/InterfaceSans.ttf"
TITLE_FONT = ROOT / "ui/fonts/DisplaySerif.ttf"


@dataclass(frozen=True)
class Chapter:
    title: str
    current: Path
    first: int
    end: int
    baseline: Path | None = None
    baseline_first: int | None = None
    baseline_end: int | None = None
    baseline_label: str = "652117e"

    @property
    def count(self) -> int:
        old_start = self.first if self.baseline_first is None else self.baseline_first
        old_count = 0 if self.baseline_end is None else self.baseline_end - old_start
        return max(self.end - self.first, old_count)


def state_report(folder: Path) -> dict:
    return json.loads((folder / "summary.json").read_text(encoding="utf-8"))


def clip(root: Path, key: str, title: str, baseline: Path | None = None, baseline_label="652117e") -> Chapter:
    source = root / key
    count = state_report(source)["frames"]
    old = baseline / key if baseline is not None else None
    if old is not None and state_report(old)["frames"] != count:
        raise ValueError(f"Matched durations differ for {key}")
    return Chapter(title, source, 0, count, old, baseline_label=baseline_label)


def phase(root: Path, key: str, title: str, start: str, stop: str | None, target=False) -> Chapter:
    source = root / key
    report = state_report(source)
    states = report["target_states" if target else "states"]
    begin = next(entry["frame"] for entry in states if entry["state"] == start)
    end = report["frames"]
    if stop is not None:
        end = next(entry["frame"] for entry in states if entry["state"] == stop and entry["frame"] > begin)
    return Chapter(title, source, max(0, begin - 1), min(report["frames"], end + 2))


def groups(before: Path, current: Path) -> dict[str, list[Chapter]]:
    return {
        "attack-comparisons": [
            clip(current, "horizontal", "Horizontal slash", before),
            clip(current, "reverse", "Reverse slash", before),
            clip(current, "overhead", "Overhead slash", before),
            clip(current, "thrust", "Thrust", before),
        ],
        "combo-and-handedness": [
            clip(current, "combo", "Three-hit combo"),
            clip(current, "near", "Near-hand attack"),
            clip(current, "far", "Far-hand attack"),
            clip(current, "dual", "Alternating dual-wield attacks"),
        ],
        "damage-reactions": [
            clip(current, "light", "Light hit reaction"),
            clip(current, "stagger", "Stagger"),
            clip(current, "ground", "Ground knockback"),
            phase(current, "airborne", "Airborne knockback", "airborne_knockback", "knockdown"),
            phase(current, "knockdown", "Knockdown", "airborne_knockback", "grounded"),
            phase(current, "knockdown", "Grounded", "grounded", "get_up"),
            phase(current, "knockdown", "Get up", "get_up", "idle"),
            clip(current, "fatal", "Death"),
        ],
        "training-yard-scenarios": [
            clip(current, "yard-light", "Normal hit and reaction"),
            clip(current, "yard-heavy", "Heavy hit and knockdown"),
            phase(current, "yard-cycle", "Knockdown and get up", "knockdown", None, target=True),
            clip(current, "yard-fatal", "Fatal hit and death"),
            clip(current, "yard-interrupt", "Attack interruption"),
            clip(current, "yard-cycle", "Full Training Yard cycle"),
        ],
    }


def recovery_pair(before: Path, current: Path, key: str, title: str) -> Chapter:
    old = phase(before, key, title, "get_up", "idle")
    new = phase(current, key, title, "get_up", "idle")
    return Chapter(title, new.current, max(0, new.first - 6), new.end + 8,
                   old.current, max(0, old.first - 6), old.end + 8, "e01e011")


def polish_groups(before: Path, current: Path) -> dict[str, list[Chapter]]:
    gameplay = clip(current, "yard-gameplay", "Movement and combat controls")
    return {
        "attack-comparisons": [
            clip(current, "overhead", "Overhead slash", before, "e01e011"),
            clip(current, "thrust", "Thrust", before, "e01e011"),
            clip(current, "horizontal", "Horizontal slash", before, "e01e011"),
            clip(current, "reverse", "Reverse slash", before, "e01e011"),
        ],
        "recovery-and-death": [
            recovery_pair(before, current, "knockdown", "Get up · one sword"),
            recovery_pair(before, current, "dual-knockdown", "Get up · dual wield"),
            clip(current, "fatal", "Death · terminal pose"),
        ],
        "training-yard-gameplay": [
            clip(current, "yard-cycle", "Confirmed hit · full combat cycle"),
            Chapter(gameplay.title, gameplay.current, 0, 92),
            Chapter("Combat diagnostics and reset", gameplay.current, 92, gameplay.end),
        ],
    }


def chapter_header(chapter: Chapter, width: int) -> Image.Image:
    header = Image.new("RGB", (width, HEADER), PAPER)
    draw = ImageDraw.Draw(header)
    draw.text((17, 6), chapter.title, font=ImageFont.truetype(TITLE_FONT, 24), fill=INK)
    subtitle = ImageFont.truetype(FONT, 16)
    if chapter.baseline is not None:
        draw.text((17, 39), f"Before · {chapter.baseline_label}", font=subtitle, fill=INK)
        draw.text((FRAME_SIZE[0] + 17, 39), "After · current rig", font=subtitle, fill=INK)
    return header


def tags(chapters: list[Chapter], rate: int, path: Path) -> int:
    cursor = 0
    lines = [";FFMETADATA1"]
    for chapter in chapters:
        end = cursor + chapter.count * rate
        lines += ["[CHAPTER]", f"TIMEBASE=1/{FPS}", f"START={cursor}", f"END={end}", f"title={chapter.title}"]
        cursor = end
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return cursor


def frames_for(chapter: Chapter, width: int):
    frame = Image.new("RGB", (width, FRAME_SIZE[1] + HEADER), "#202a36")
    frame.paste(chapter_header(chapter, width), (0, 0))
    sources = [(chapter.current, chapter.first, chapter.end)]
    if chapter.baseline is not None:
        first = chapter.first if chapter.baseline_first is None else chapter.baseline_first
        end = chapter.end if chapter.baseline_end is None else chapter.baseline_end
        sources.insert(0, (chapter.baseline, first, end))
    offset = (width - len(sources) * FRAME_SIZE[0]) // 2
    for tick in range(chapter.count):
        for column, (source, first, end) in enumerate(sources):
            index = min(first + tick, end - 1)
            with Image.open(source / f"{index:04}.png") as image:
                if image.width * FRAME_SIZE[1] != image.height * FRAME_SIZE[0]:
                    raise ValueError(f"Unexpected native frame aspect in {source}")
                rgb = image.convert("RGB")
                if rgb.size != FRAME_SIZE:
                    rgb = rgb.resize(FRAME_SIZE, Image.Resampling.LANCZOS)
                frame.paste(rgb, (offset + column * FRAME_SIZE[0], HEADER))
        yield frame.tobytes()


def render(name: str, chapters: list[Chapter], output: Path, temp: Path) -> None:
    width = FRAME_SIZE[0] * (2 if any(chapter.baseline is not None for chapter in chapters) else 1)
    metadata = temp / f"{name}.ffmeta"
    length = tags(chapters, 1, metadata)
    codec = ["-c:v", "libx264", "-preset", "fast", "-crf", "19", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-threads", "2"]
    normal = output / f"{name}.mp4"
    base = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
    size = f"{width}x{FRAME_SIZE[1] + HEADER}"
    command = base + ["-f", "rawvideo", "-pixel_format", "rgb24", "-video_size", size,
                      "-framerate", str(FPS), "-i", "pipe:0", "-i", str(metadata),
                      "-map_metadata", "1", "-map_chapters", "1", *codec, str(normal)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for chapter in chapters:
            for frame in frames_for(chapter, width):
                encoder.stdin.write(frame)
        encoder.stdin.close()
        if encoder.wait() != 0:
            raise RuntimeError(f"Cannot encode {normal.name}")
    slow_metadata = temp / f"{name}-slow.ffmeta"
    slow_length = tags(chapters, 4, slow_metadata)
    subprocess.run(base + ["-i", str(normal), "-i", str(slow_metadata), "-map_metadata", "1", "-map_chapters", "1",
                           "-vf", "setpts=4*PTS,fps=30,tpad=stop_mode=clone:stop_duration=0.2",
                           "-frames:v", str(slow_length), *codec, str(output / f"{name}-slow.mp4")], check=True)
    print(f"{name}: {length / FPS:.2f}s normal, {slow_length / FPS:.2f}s quarter speed", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--pass-four", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as directory:
        collection = polish_groups(args.before, args.current) if args.pass_four else groups(args.before, args.current)
        for name, chapters in collection.items():
            render(name, chapters, args.output, Path(directory))


if __name__ == "__main__":
    main()
