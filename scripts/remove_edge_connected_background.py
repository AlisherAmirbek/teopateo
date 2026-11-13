#!/usr/bin/env python3
"""Remove a light background from a mascot animation.

This is intended for mascot/asset exports on a white or off-white canvas. It
removes both the outer canvas and enclosed light gaps while retaining ring-like
white details, such as Teo's eyes.
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import tempfile
from fractions import Fraction
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw


MAX_SOLID_DETAIL_PIXELS = 16


def run(command: list[str]) -> None:
    subprocess.run(command, check=True)


def first_light_pixel(mask: Image.Image) -> tuple[int, int] | None:
    bounds = mask.getbbox()
    if bounds is None:
        return None

    left, top, right, _ = bounds
    row_bounds = mask.crop((left, top, right, top + 1)).getbbox()
    if row_bounds is None:
        raise RuntimeError("Mask bounds did not contain a light pixel.")
    return left + row_bounds[0], top


def extract_component(remaining: Image.Image, seed: tuple[int, int]) -> Image.Image:
    flooded = remaining.copy()
    ImageDraw.floodfill(flooded, seed, 128, thresh=0)
    return flooded.point(lambda pixel: 255 if pixel == 128 else 0)


def touches_frame_edge(component: Image.Image) -> bool:
    bounds = component.getbbox()
    if bounds is None:
        return False
    left, top, right, bottom = bounds
    return left == 0 or top == 0 or right == component.width or bottom == component.height


def contains_enclosed_detail(component: Image.Image) -> bool:
    bounds = component.getbbox()
    if bounds is None:
        return False

    cropped = component.crop(bounds)
    inverse = ImageChops.invert(cropped)
    border_seeds = (
        [(x, 0) for x in range(cropped.width)]
        + [(x, cropped.height - 1) for x in range(cropped.width)]
        + [(0, y) for y in range(1, cropped.height - 1)]
        + [(cropped.width - 1, y) for y in range(1, cropped.height - 1)]
    )
    for seed in border_seeds:
        if inverse.getpixel(seed) == 255:
            ImageDraw.floodfill(inverse, seed, 128, thresh=0)

    enclosed = inverse.point(lambda pixel: 255 if pixel == 255 else 0)
    return enclosed.getbbox() is not None


def is_small_detail(component: Image.Image) -> bool:
    return component.histogram()[255] <= MAX_SOLID_DETAIL_PIXELS


def removable_light_pixels(light_pixels: Image.Image) -> Image.Image:
    remaining = light_pixels.copy()
    removable = Image.new("L", light_pixels.size, 0)

    while True:
        seed = first_light_pixel(remaining)
        if seed is None:
            return removable

        component = extract_component(remaining, seed)
        remaining = ImageChops.subtract(remaining, component)
        if touches_frame_edge(component) or (
            not contains_enclosed_detail(component) and not is_small_detail(component)
        ):
            removable = ImageChops.lighter(removable, component)


def video_fps(path: Path) -> str:
    output = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "v:0",
            "-show_entries",
            "stream=avg_frame_rate,r_frame_rate",
            "-of",
            "json",
            str(path),
        ],
        text=True,
    )
    stream = json.loads(output)["streams"][0]
    rate = stream.get("avg_frame_rate") or stream.get("r_frame_rate") or "24/1"
    fraction = Fraction(rate)
    return str(float(fraction)) if fraction.denominator != 1 else str(fraction.numerator)


def transparent_frame(
    source: Path,
    destination: Path,
    saturation_threshold: int,
    value_threshold: int,
) -> None:
    image = Image.open(source).convert("RGBA")
    hue, saturation, value = image.convert("RGB").convert("HSV").split()
    del hue

    low_saturation = saturation.point(lambda pixel: 255 if pixel < saturation_threshold else 0)
    high_value = value.point(lambda pixel: 255 if pixel > value_threshold else 0)
    light_pixels = ImageChops.multiply(low_saturation, high_value)

    alpha = removable_light_pixels(light_pixels).point(lambda pixel: 0 if pixel == 255 else 255)
    image.putalpha(alpha)
    image.save(destination)


def process_frames(
    frames_dir: Path,
    transparent_dir: Path,
    saturation_threshold: int,
    value_threshold: int,
    preview: Path | None,
) -> int:
    transparent_dir.mkdir(parents=True, exist_ok=True)
    frame_paths = sorted(frames_dir.glob("frame_*.png"))

    for index, frame_path in enumerate(frame_paths, start=1):
        output_path = transparent_dir / frame_path.name
        transparent_frame(frame_path, output_path, saturation_threshold, value_threshold)
        if index == 1 and preview is not None:
            preview.parent.mkdir(parents=True, exist_ok=True)
            Image.open(output_path).save(preview)

    return len(frame_paths)


def default_output_path(input_path: Path, codec: str, append_reverse: bool) -> Path:
    suffix = "transparent_hevc_alpha" if codec == "hevc-alpha" else "transparent"
    if append_reverse:
        suffix += "_pingpong"
    extension = ".webm" if codec == "vp9-webm" else ".mov"
    return input_path.with_name(f"{input_path.stem}_{suffix}{extension}")


def link_or_copy(source: Path, destination: Path) -> None:
    if source.stat().st_dev == destination.parent.stat().st_dev:
        destination.hardlink_to(source)
    else:
        shutil.copy2(source, destination)


def append_reversed_frames(transparent_dir: Path, combined_dir: Path) -> int:
    combined_dir.mkdir(parents=True, exist_ok=True)
    frame_paths = sorted(transparent_dir.glob("frame_*.png"))
    sequence = frame_paths + list(reversed(frame_paths[1:-1]))

    for index, frame_path in enumerate(sequence, start=1):
        link_or_copy(frame_path, combined_dir / f"frame_{index:06d}.png")

    return len(sequence)


def encode_prores(
    transparent_dir: Path,
    output_path: Path,
    fps: str,
) -> None:
    run(
        [
            "ffmpeg",
            "-y",
            "-framerate",
            fps,
            "-i",
            str(transparent_dir / "frame_%06d.png"),
            "-an",
            "-c:v",
            "prores_ks",
            "-profile:v",
            "4444",
            "-pix_fmt",
            "yuva444p10le",
            str(output_path),
        ]
    )


def encode_hevc_alpha(prores_path: Path, output_path: Path) -> None:
    run(
        [
            "avconvert",
            "--source",
            str(prores_path),
            "--preset",
            "PresetHEVCHighestQualityWithAlpha",
            "--output",
            str(output_path),
            "--replace",
        ]
    )


def encode_vp9_webm(
    transparent_dir: Path,
    output_path: Path,
    fps: str,
    crf: int,
) -> None:
    run(
        [
            "ffmpeg",
            "-y",
            "-framerate",
            fps,
            "-i",
            str(transparent_dir / "frame_%06d.png"),
            "-an",
            "-c:v",
            "libvpx-vp9",
            "-pix_fmt",
            "yuva420p",
            "-auto-alt-ref",
            "0",
            "-crf",
            str(crf),
            "-b:v",
            "0",
            str(output_path),
        ]
    )


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Create a transparent animation by removing light edge-connected background pixels."
    )
    parser.add_argument("input", type=Path, help="Input video with a light canvas background.")
    parser.add_argument("-o", "--output", type=Path, help="Output path next to the input by default.")
    parser.add_argument("--preview", type=Path, help="Optional transparent PNG preview path.")
    parser.add_argument(
        "--append-reverse",
        action="store_true",
        help="Append a reversed copy of the transparent frames, creating a forward-then-backward animation.",
    )
    parser.add_argument(
        "--codec",
        choices=["hevc-alpha", "prores4444", "vp9-webm"],
        default="hevc-alpha",
        help="Output codec. hevc-alpha is smaller and native to Apple platforms; prores4444 is a large editing intermediate; vp9-webm is tiny but not native iOS.",
    )
    parser.add_argument(
        "--vp9-crf",
        type=int,
        default=34,
        help="VP9 quality when --codec vp9-webm is used. Lower is higher quality/larger file.",
    )
    parser.add_argument(
        "--saturation-threshold",
        type=int,
        default=90,
        help="Treat pixels below this HSV saturation as background candidates.",
    )
    parser.add_argument(
        "--value-threshold",
        type=int,
        default=185,
        help="Treat pixels above this HSV value/brightness as background candidates.",
    )
    parser.add_argument(
        "--size",
        type=int,
        default=512,
        help="Square output dimension. The source is fitted without cropping.",
    )
    parser.add_argument(
        "--playback-speed",
        type=float,
        default=1.0,
        help="Playback speed multiplier. Values below 1 make the animation slower.",
    )
    parser.add_argument(
        "--smooth-fps",
        type=int,
        help="Motion-interpolate the retimed animation to this frame rate.",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    expanded_input_path = args.input.expanduser()
    if not expanded_input_path.exists():
        raise FileNotFoundError(expanded_input_path)
    input_path = expanded_input_path.resolve()
    output_path = (
        args.output or default_output_path(input_path, args.codec, args.append_reverse)
    ).expanduser().absolute()
    preview_path = args.preview.expanduser().absolute() if args.preview else None

    if args.size <= 0:
        raise ValueError("--size must be greater than zero.")
    if args.playback_speed <= 0:
        raise ValueError("--playback-speed must be greater than zero.")
    if args.smooth_fps is not None and args.smooth_fps <= 0:
        raise ValueError("--smooth-fps must be greater than zero.")

    if args.smooth_fps is None:
        fps = str(float(Fraction(video_fps(input_path)) * Fraction(str(args.playback_speed))))
    else:
        fps = str(args.smooth_fps)

    with tempfile.TemporaryDirectory(prefix="edge-bg-remove-") as temp_dir_name:
        temp_dir = Path(temp_dir_name)
        frames_dir = temp_dir / "frames"
        transparent_dir = temp_dir / "transparent"
        frames_dir.mkdir()

        extraction_filters = [
            f"scale={args.size}:{args.size}:force_original_aspect_ratio=decrease",
            f"pad={args.size}:{args.size}:(ow-iw)/2:(oh-ih)/2:color=white",
        ]
        if args.smooth_fps is not None:
            extraction_filters += [
                f"setpts=PTS/{args.playback_speed}",
                f"minterpolate=fps={args.smooth_fps}:mi_mode=mci:mc_mode=aobmc:"
                "me_mode=bidir:vsbmc=1",
            ]

        run(
            [
                "ffmpeg",
                "-y",
                "-i",
                str(input_path),
                "-vf",
                ",".join(extraction_filters),
                str(frames_dir / "frame_%06d.png"),
            ]
        )
        frame_count = process_frames(
            frames_dir,
            transparent_dir,
            args.saturation_threshold,
            args.value_threshold,
            preview_path,
        )
        if frame_count == 0:
            raise RuntimeError("No frames were extracted from the input video.")

        output_frames_dir = transparent_dir
        if args.append_reverse:
            output_frames_dir = temp_dir / "transparent_pingpong"
            frame_count = append_reversed_frames(transparent_dir, output_frames_dir)

        output_path.parent.mkdir(parents=True, exist_ok=True)
        if args.codec == "prores4444":
            encode_prores(output_frames_dir, output_path, fps)
        elif args.codec == "hevc-alpha":
            intermediate_path = temp_dir / "transparent_intermediate.mov"
            encode_prores(output_frames_dir, intermediate_path, fps)
            encode_hevc_alpha(intermediate_path, output_path)
        else:
            encode_vp9_webm(output_frames_dir, output_path, fps, args.vp9_crf)

    print(f"Wrote {output_path}")
    print(f"Frames: {frame_count}")
    if preview_path is not None:
        print(f"Wrote {preview_path}")


if __name__ == "__main__":
    main()
