#!/usr/bin/env python3
"""Measure a launch screen recording, frame by frame.

Point it at a screen recording of a cold start and it reports when the mark first
appears, how big it is in the OS layer and in Flutter, and whether anything
flashed, doubled or jumped in between. See docs/launch-screen.md for how to record
on each platform.

    python3 scripts/measure_launch_frames.py launch.mp4 --logical-width 393

Needs ffmpeg on PATH and Pillow (python3 -m pip install --user pillow).
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from dataclasses import dataclass

try:
    from PIL import Image, ImageChops, ImageDraw, ImageStat
except ImportError:  # pragma: no cover
    sys.exit(
        "Pillow is missing. Install it with:\n"
        "    python3 -m pip install --user pillow"
    )

# The brand ink field, and the two things we look for on top of it.
INK_LUMA = 14
BRIGHT = 200  # the off-white of the "90" artwork and of the type
LIME_MIN_GREEN = 55
LIME_OVER_RED = 8
LIME_OVER_BLUE = 25


@dataclass
class Frame:
    index: int
    time_ms: float
    mark_box: tuple[int, int, int, int] | None
    mark_px: int
    lime_px: int
    corner_luma: float
    delta_px: int  # how many pixels changed since the previous frame


def _read_token(stream) -> bytes | None:
    token = b""
    while True:
        char = stream.read(1)
        if not char:
            return None
        if char in b" \t\r\n":
            if token:
                return token
            continue
        if char == b"#":
            while char not in (b"\n", b""):
                char = stream.read(1)
            continue
        token += char


def _read_exact(stream, count: int) -> bytes:
    """A pipe hands back what it has, not what was asked for, so keep reading."""
    chunks = []
    remaining = count
    while remaining > 0:
        chunk = stream.read(remaining)
        if not chunk:
            break
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def _frames(path: str, max_width: int | None):
    """Yield decoded frames straight off an ffmpeg pipe, so nothing hits disk."""
    command = ["ffmpeg", "-loglevel", "error", "-i", path]
    if max_width:
        command += ["-vf", f"scale={max_width}:-1"]
    command += ["-f", "image2pipe", "-vcodec", "ppm", "-"]
    process = subprocess.Popen(command, stdout=subprocess.PIPE)
    assert process.stdout is not None
    try:
        while True:
            magic = _read_token(process.stdout)
            if magic is None:
                break
            if magic != b"P6":
                raise SystemExit(f"unexpected frame format {magic!r} from ffmpeg")
            width = int(_read_token(process.stdout))
            height = int(_read_token(process.stdout))
            # _read_token consumes the whitespace byte that ends each header field,
            # so the pixels start exactly here.
            _read_token(process.stdout)  # maxval
            data = _read_exact(process.stdout, width * height * 3)
            if len(data) < width * height * 3:
                break
            yield Image.frombytes("RGB", (width, height), data)
    finally:
        process.stdout.close()
        process.wait()


def _probe(path: str) -> tuple[float, int, int]:
    out = subprocess.run(
        [
            "ffprobe", "-v", "error", "-select_streams", "v:0",
            "-show_entries", "stream=avg_frame_rate,width,height",
            "-of", "default=noprint_wrappers=1", path,
        ],
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    fields = dict(line.split("=", 1) for line in out.splitlines() if "=" in line)
    numerator, _, denominator = fields["avg_frame_rate"].partition("/")
    fps = float(numerator) / float(denominator or 1)
    return fps, int(fields["width"]), int(fields["height"])


def _measure(
    image: Image.Image,
    index: int,
    time_ms: float,
    band_px: int,
    mark_mask_px: int,
    previous: Image.Image | None,
) -> Frame:
    width, height = image.size
    centre_y = height // 2
    top = max(0, centre_y - band_px)
    bottom = min(height, centre_y + band_px)

    grey = image.convert("L")
    band = grey.crop((0, top, width, bottom)).point(lambda v: 255 if v >= BRIGHT else 0)
    box = band.getbbox()
    mark_box = None if box is None else (box[0], box[1] + top, box[2], box[3] + top)
    mark_px = band.histogram()[255]

    red, green, blue = image.split()
    lime = ImageChops.darker(
        ImageChops.subtract(green, red).point(lambda v: 255 if v > LIME_OVER_RED else 0),
        ImageChops.subtract(green, blue).point(lambda v: 255 if v > LIME_OVER_BLUE else 0),
    )
    lime = ImageChops.darker(lime, green.point(lambda v: 255 if v >= LIME_MIN_GREEN else 0))
    # The "90" artwork carries a lime dot, so the mark itself is not evidence of the pitch.
    ImageDraw.Draw(lime).rectangle(
        [
            width // 2 - mark_mask_px,
            centre_y - mark_mask_px,
            width // 2 + mark_mask_px,
            centre_y + mark_mask_px,
        ],
        fill=0,
    )
    lime_px = lime.histogram()[255]

    patch = grey.crop((0, 0, max(1, width // 10), max(1, height // 20)))
    corner = ImageStat.Stat(patch).mean[0]

    delta_px = 0
    if previous is not None:
        delta_px = ImageChops.difference(image.convert("L"), previous).point(
            lambda v: 255 if v > 6 else 0
        ).histogram()[255]

    return Frame(index, time_ms, mark_box, mark_px, lime_px, corner, delta_px)


def _fmt_box(box: tuple[int, int, int, int] | None) -> str:
    if box is None:
        return "-"
    left, top, right, bottom = box
    return f"{right - left}x{bottom - top} at ({left + right >> 1}, {top + bottom >> 1})"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("video", help="screen recording of a cold start")
    parser.add_argument(
        "--logical-width",
        type=float,
        default=None,
        help="logical width of the device in dp/pt, e.g. 393. Used to report dp.",
    )
    parser.add_argument(
        "--expect-dp",
        type=float,
        default=None,
        help="optional: the mark artwork's intended width in dp, checked absolutely",
    )
    parser.add_argument(
        "--band",
        type=float,
        default=60.0,
        help="half-height in dp of the strip searched for the mark (default 60)",
    )
    parser.add_argument("--max-width", type=int, default=None, help="downscale before measuring")
    parser.add_argument(
        "--draw-ms",
        type=int,
        default=1500,
        help="length of the splash sequence in ms, matching kSplashDrawMs (default 1500)",
    )
    parser.add_argument(
        "--settle-pixels",
        type=int,
        default=300,
        help="pixels that must differ from the first or last frame to count as change "
        "(default 300)",
    )
    parser.add_argument("--json", action="store_true", help="machine-readable output")
    args = parser.parse_args()

    fps, width, height = _probe(args.video)
    if args.max_width and args.max_width < width:
        width = args.max_width
    scale = (width / args.logical_width) if args.logical_width else None
    band_px = int(args.band * (scale or 3.0))

    frames: list[Frame] = []
    previous = None
    first_luma = None
    last_luma = None
    for index, image in enumerate(_frames(args.video, args.max_width)):
        frames.append(
            _measure(
                image,
                index,
                index * 1000.0 / fps,
                band_px,
                int(80 * (scale or 3.0)),
                previous,
            )
        )
        previous = image.convert("L")
        if first_luma is None:
            first_luma = previous
        last_luma = previous

    if not frames:
        raise SystemExit("no frames decoded")

    visible = [f for f in frames if f.mark_px > 40]
    if not visible:
        raise SystemExit(
            "the mark never appears in this recording. Check that the strip at the "
            "vertical centre is in frame and that the recording is not black."
        )

    first = visible[0]
    settled = frames[-1]
    peak_lime = max(f.lime_px for f in frames)
    lime_start = next((f for f in frames if f.lime_px > 40), None)
    lime_full = (
        next((f for f in frames if f.lime_px >= peak_lime * 0.95), None)
        if peak_lime > 40
        else None
    )

    # The first frames after the mark appears are the OS layer; the last frame is the
    # settled Flutter composition. Same artwork, so the boxes should be identical.
    os_box = next(f.mark_box for f in visible if f.mark_box)
    fl_box = settled.mark_box

    checks: list[tuple[str, bool, str]] = []

    if os_box and fl_box:
        os_w, os_h = os_box[2] - os_box[0], os_box[3] - os_box[1]
        fl_w, fl_h = fl_box[2] - fl_box[0], fl_box[3] - fl_box[1]
        size_delta = max(abs(os_w - fl_w), abs(os_h - fl_h))
        os_cx, os_cy = (os_box[0] + os_box[2]) / 2, (os_box[1] + os_box[3]) / 2
        fl_cx, fl_cy = (fl_box[0] + fl_box[2]) / 2, (fl_box[1] + fl_box[3]) / 2
        shift = max(abs(os_cx - fl_cx), abs(os_cy - fl_cy))
        tolerance = 1.5 * (scale or 3.0)
        checks.append(
            (
                "mark does not jump at the handover",
                size_delta <= tolerance and shift <= tolerance,
                f"size changed by {size_delta:.0f}px, centre moved by {shift:.0f}px "
                f"(tolerance {tolerance:.0f}px = 1.5dp)",
            )
        )
        if scale and args.expect_dp:
            checks.append(
                (
                    "mark is the intended size",
                    abs(os_w / scale - args.expect_dp) <= 2.0,
                    f"the OS layer draws the artwork {os_w / scale:.1f}dp wide, "
                    f"expected {args.expect_dp:.0f}dp",
                )
            )
        checks.append(
            (
                "mark is centred horizontally",
                abs(os_cx - width / 2) <= tolerance,
                f"centre x {os_cx:.0f} of {width}",
            )
        )

    flash = [
        f
        for f in frames
        if f.index >= first.index and abs(f.corner_luma - INK_LUMA) > 8
    ]
    checks.append(
        (
            "no flash between the layers",
            not flash,
            "every frame stays on the ink field"
            if not flash
            else f"{len(flash)} frames left the ink field, worst luma "
            f"{max(abs(f.corner_luma - INK_LUMA) for f in flash):.0f} away",
        )
    )

    ghost = max(f.mark_px for f in frames)
    checks.append(
        (
            "no doubled or dissolving mark",
            ghost <= settled.mark_px * 1.6,
            f"peak mark coverage {ghost}px against {settled.mark_px}px settled",
        )
    )

    # Frame-to-frame change is the wrong ruler for the tail of an ease-out: the last few
    # frames each move a handful of pixels while the whole fade is still finishing. Compare
    # against the first and last frames instead, which is where the sequence starts and ends.
    def _differs_from(reference, image) -> bool:
        changed = ImageChops.difference(image.convert("L"), reference).point(
            lambda v: 255 if v > 6 else 0
        )
        return changed.histogram()[255] > args.settle_pixels

    moved = None
    settle = None
    for index, image in enumerate(_frames(args.video, args.max_width)):
        if moved is None and first_luma is not None and _differs_from(first_luma, image):
            moved = frames[index]
        if last_luma is not None and _differs_from(last_luma, image):
            settle = frames[index]

    if moved and settle:
        draw_ms = settle.time_ms - moved.time_ms
        # The choreography starts at 60ms and ends at 880ms of a 900ms reference sequence,
        # so the moving part is 0.911 of whatever kSplashDrawMs is set to.
        expected = args.draw_ms * (880 - 60) / 900.0
        tolerance = max(120.0, expected * 0.15)
        checks.append(
            (
                f"the sequence runs for about {args.draw_ms / 1000:.1f}s",
                abs(draw_ms - expected) <= tolerance,
                f"{draw_ms:.0f}ms of movement against {expected:.0f}ms expected for a "
                f"{args.draw_ms}ms sequence",
            )
        )
    if lime_start and moved:
        checks.append(
            (
                "the mark is on screen before the pitch moves",
                lime_start.index > first.index,
                f"mark at {first.time_ms:.0f}ms, pitch at {lime_start.time_ms:.0f}ms",
            )
        )

    if args.json:
        import json

        print(
            json.dumps(
                {
                    "fps": fps,
                    "frames": len(frames),
                    "resolution": [width, height],
                    "scale": scale,
                    "mark_first_ms": first.time_ms,
                    "pitch_first_ms": lime_start.time_ms if lime_start else None,
                    "pitch_full_ms": lime_full.time_ms if lime_full else None,
                    "os_box": os_box,
                    "settled_box": fl_box,
                    "checks": [{"name": n, "pass": ok, "detail": d} for n, ok, d in checks],
                },
                indent=2,
            )
        )
        return 0 if all(ok for _, ok, _ in checks) else 1

    print(f"{args.video}: {width}x{height} at {fps:.1f}fps, {len(frames)} frames")
    if scale:
        print(f"logical width {args.logical_width:.0f} -> {scale:.2f}px per dp")
    print()
    def _ms(frame: Frame | None) -> str:
        return f"{frame.time_ms:.0f}ms" if frame else "not found"

    print(f"  mark first visible      {first.time_ms:>8.0f}ms")
    print(f"  first moving frame      {_ms(moved):>10}")
    print(f"  settled frame           {_ms(settle):>10}")
    print(f"  OS layer mark           {_fmt_box(os_box)}")
    print(f"  settled mark            {_fmt_box(fl_box)}")
    print()
    for name, ok, detail in checks:
        print(f"  {'PASS' if ok else 'FAIL'}  {name}: {detail}")
    print()
    failures = sum(1 for _, ok, _ in checks if not ok)
    print("all checks passed" if not failures else f"{failures} check(s) failed")
    return 0 if not failures else 1


if __name__ == "__main__":
    raise SystemExit(main())
