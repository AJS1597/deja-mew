#!/usr/bin/env python3
"""Prepare hand-drawn cat animation frames for the game.

The source PNGs are large canvases with lots of transparent padding. This
crops every frame to its visible pixels, scales them all by the same factor so
the motion does not jitter, and centres them on a shared 20x16 canvas.

The two transparent pixels under the paws keep the feet on the same line as the
20x12 graybox sprite, so the player script's existing ground offset works for
every animation.

By default every frame is centred on its own visible pixels. For an animation
whose body stays put and only one limb moves (an idle where the tail swishes),
that makes the body drift sideways as the limb changes the frame's width; pass
`--align shared` to crop every frame with one common window instead.

`--scale N` multiplies the output canvas (and padding) by N, e.g. `--scale 4`
writes 80x64 frames for higher-resolution displays. The in-game sprite is then
scaled by 1/N so its footprint is unchanged.

Usage:
    python3 tools/prepare_cat_animation.py walk
    python3 tools/prepare_cat_animation.py idle --align shared
    python3 tools/prepare_cat_animation.py walk --scale 4
"""

import argparse
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "assets" / "sprites"

## Base (1x) frame size and the transparent padding under the paws.
CANVAS = (20, 16)
BOTTOM_PAD = 2


def prepare(state: str, align: str = "center", scale_factor: int = 1) -> None:
    canvas = (CANVAS[0] * scale_factor, CANVAS[1] * scale_factor)
    bottom_pad = BOTTOM_PAD * scale_factor

    source = SPRITES / f"cat_{state}_anim"
    target = SPRITES / f"cat_{state}"
    paths = sorted(source.glob("*.png"))
    if not paths:
        # Single-frame animation: a lone `<state>.png` inside the cat_<state> dir.
        single = target / f"{state}.png"
        if single.exists():
            paths = [single]
    if not paths:
        raise SystemExit(f"no PNGs in {source.relative_to(ROOT)}")

    images = []
    bboxes = []
    for path in paths:
        image = Image.open(path).convert("RGBA")
        bbox = image.getbbox()
        if bbox is None:
            raise SystemExit(f"{path.relative_to(ROOT)} is fully transparent")
        images.append(image)
        bboxes.append(bbox)

    # One scale for the whole set, limited by the tallest and widest frame.
    content_width = canvas[0]
    content_height = canvas[1] - bottom_pad
    if align == "shared":
        # One crop window for every frame, so the frames keep their relative
        # positions and a still body cannot drift. Keep a margin of a base pixel
        # (scaled) because the outermost frame now fills the window.
        window = (
            min(bbox[0] for bbox in bboxes),
            min(bbox[1] for bbox in bboxes),
            max(bbox[2] for bbox in bboxes),
            max(bbox[3] for bbox in bboxes),
        )
        images = [image.crop(window) for image in images]
        content_width -= 2 * scale_factor
    else:
        images = [image.crop(bbox) for image, bbox in zip(images, bboxes)]

    scale = min(
        content_width / max(image.width for image in images),
        content_height / max(image.height for image in images),
    )

    target.mkdir(parents=True, exist_ok=True)
    for index, image in enumerate(images, start=1):
        size = (
            max(1, round(image.width * scale)),
            max(1, round(image.height * scale)),
        )
        frame = Image.new("RGBA", canvas, (0, 0, 0, 0))
        scaled = image.resize(size, Image.LANCZOS)
        frame.paste(
            scaled,
            (
                (canvas[0] - size[0]) // 2,
                canvas[1] - bottom_pad - size[1],
            ),
        )
        out = target / f"cat_{state}_{index:02d}.png"
        frame.save(out)
        print(f"wrote {out.relative_to(ROOT)} ({size[0]}x{size[1]} in {canvas[0]}x{canvas[1]})")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Prepare cat animation frames.")
    parser.add_argument("state", nargs="?", default="walk")
    parser.add_argument("--align", choices=("center", "shared"), default="center")
    parser.add_argument("--scale", type=int, default=1,
                        help="output canvas multiplier (e.g. 4 -> 80x64 frames)")
    args = parser.parse_args()
    prepare(args.state, args.align, args.scale)
