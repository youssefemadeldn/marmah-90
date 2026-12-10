#!/usr/bin/env python3
"""Generate the native launch-screen assets for both Flutter apps from one master.

Source of truth: <app>/assets/brand/icon.png (the 512 px brand tile, square).

Why this exists
---------------
Android 12 and up draws the splash icon inside a 288 dp canvas and masks everything
outside a centred circle 192 dp across (two thirds of the canvas). If the artwork fills
the canvas, the mask slices the corners and any mark that reaches the edges, which is
exactly what the old drawable-xxhdpi/splash_logo.png did. The fix is padding: draw the
tile at 104 dp in the middle of a 288 dp transparent canvas, so nothing can be clipped.

iOS needs no padding: the launch storyboard centres the image itself, so the imageset
holds the tile at 1x/2x/3x of its point size.

Run from the repo root:

    python3 scripts/generate_launch_assets.py

Requires Pillow.
"""
from __future__ import annotations

import pathlib
import sys

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    sys.exit("Pillow is required: python3 -m pip install pillow")

REPO = pathlib.Path(__file__).resolve().parent.parent

# One place for every number the launch screens depend on.
TILE_DP = 104          # the mark, as drawn in Flutter and on both OS layers
SPLASH_CANVAS_DP = 288  # Android 12+ icon canvas; the visible circle is 2/3 of this
IOS_SCALES = (1, 2, 3)

APPS = ("player_app", "admin_app")
DENSITIES = (("mdpi", 1.0), ("hdpi", 1.5), ("xhdpi", 2.0), ("xxhdpi", 3.0), ("xxxhdpi", 4.0))


def master(app: str) -> Image.Image:
    path = REPO / app / "assets" / "brand" / "icon.png"
    if not path.exists():
        sys.exit(f"missing master: {path}")
    return Image.open(path).convert("RGBA")


def write_android(app: str) -> None:
    src = master(app)
    res = REPO / app / "android" / "app" / "src" / "main" / "res"
    for name, scale in DENSITIES:
        canvas_px = round(SPLASH_CANVAS_DP * scale)
        tile_px = round(TILE_DP * scale)
        canvas = Image.new("RGBA", (canvas_px, canvas_px), (0, 0, 0, 0))
        tile = src.resize((tile_px, tile_px), Image.LANCZOS)
        offset = (canvas_px - tile_px) // 2
        canvas.alpha_composite(tile, (offset, offset))
        out_dir = res / f"drawable-{name}"
        out_dir.mkdir(parents=True, exist_ok=True)
        out = out_dir / "splash_icon.png"
        canvas.save(out, optimize=True)
        print(f"  {out.relative_to(REPO)}  {canvas_px}x{canvas_px}px canvas, {tile_px}px tile")

    legacy = res / "drawable-xxhdpi" / "splash_logo.png"
    if legacy.exists():
        legacy.unlink()
        print(f"  removed {legacy.relative_to(REPO)}")


def write_ios(app: str) -> None:
    src = master(app)
    imageset = REPO / app / "ios" / "Runner" / "Assets.xcassets" / "LaunchTile.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    for scale in IOS_SCALES:
        px = TILE_DP * scale
        name = "LaunchTile.png" if scale == 1 else f"LaunchTile@{scale}x.png"
        src.resize((px, px), Image.LANCZOS).save(imageset / name, optimize=True)
        print(f"  {(imageset / name).relative_to(REPO)}  {px}x{px}px")
    (imageset / "Contents.json").write_text(
        "{\n"
        '  "images" : [\n'
        '    { "filename" : "LaunchTile.png", "idiom" : "universal", "scale" : "1x" },\n'
        '    { "filename" : "LaunchTile@2x.png", "idiom" : "universal", "scale" : "2x" },\n'
        '    { "filename" : "LaunchTile@3x.png", "idiom" : "universal", "scale" : "3x" }\n'
        "  ],\n"
        '  "info" : { "author" : "xcode", "version" : 1 }\n'
        "}\n",
        encoding="utf-8",
    )


def main() -> None:
    for app in APPS:
        print(f"{app}:")
        write_android(app)
        write_ios(app)
    print(
        "\nDone. Android: 288 dp canvas with a 104 dp tile, so the 192 dp circle mask "
        "cannot touch the artwork. iOS: 104 pt tile at 1x/2x/3x."
    )


if __name__ == "__main__":
    main()
