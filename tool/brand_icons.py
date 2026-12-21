# SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
# SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
# SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
# SPDX-License-Identifier: Apache-2.0
"""Render the Loon8 launcher and app icons from the bundled logo.

The mark is ``assets/logos/loon8-logo-small.svg`` - the only logo the app
ships in mark form; the wordmark is ``assets/logos/loon8-logo.svg``. Every
platform icon is that mark centred on the brand ink (``#0A0F18``), so the app
carries one logo everywhere: Android, iOS, macOS, Windows, Web and the taskbar.

Written files (all committed, so a plain build never runs this script):

- ``android/app/src/main/res/mipmap-*/ic_launcher.png``
- ``ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png``
- ``macos/Runner/Assets.xcassets/AppIcon.appiconset/*.png``
- ``windows/runner/resources/app_icon.ico``
- ``web/icons/*.png`` and ``web/favicon.png``

Requires Pillow and Inkscape (for the SVG raster). Run with ``make brand``.
"""

from __future__ import annotations

import pathlib
import subprocess
import sys
import tempfile

try:
    from PIL import Image
except ImportError:  # pragma: no cover - build-tool guard
    print("ERROR: Pillow is required (pip install Pillow)", file=sys.stderr)
    sys.exit(1)

ROOT = pathlib.Path(__file__).resolve().parent.parent
MARK_SVG = ROOT / "assets" / "logos" / "loon8-logo-small.svg"
INK = (10, 15, 24, 255)  # the brand ink the splash uses (#0A0F18)
# The mark fills this fraction of the canvas so it sits inside every
# launcher mask (Android adaptive safe zone, iOS rounded square).
MARK_FRACTION = 0.68


def render_mark() -> Image.Image:
    """Rasterize the logo mark SVG at 1024 px with Inkscape."""
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "mark.png"
        subprocess.run(
            [
                "inkscape",
                str(MARK_SVG),
                "--export-type=png",
                f"--export-filename={out}",
                "--export-width=1024",
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return Image.open(out).convert("RGBA")


def compose(size: int, mark: Image.Image) -> Image.Image:
    """The Loon8 mark centred on the brand ink at ``size`` square."""
    inner = max(1, round(size * MARK_FRACTION))
    scaled = mark.resize((inner, inner), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), INK)
    offset = ((size - inner) // 2, (size - inner) // 2)
    canvas.alpha_composite(scaled, offset)
    return canvas.convert("RGB")


def save(img: Image.Image, path: pathlib.Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)


def main() -> None:
    mark = render_mark()

    # Android launcher raster per density (legacy 48dp icon).
    android = ROOT / "android" / "app" / "src" / "main" / "res"
    for density, px in (
        ("mdpi", 48),
        ("hdpi", 72),
        ("xhdpi", 96),
        ("xxhdpi", 144),
        ("xxxhdpi", 192),
    ):
        save(compose(px, mark), android / f"mipmap-{density}" / "ic_launcher.png")

    # iOS AppIcon set: sizes are points at a scale; the canvas is points*scale.
    ios = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    ios_sizes = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, px in ios_sizes.items():
        save(compose(px, mark), ios / name)

    # macOS AppIcon set.
    macos = ROOT / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    macos_sizes = {
        "app_icon_16.png": 16,
        "app_icon_32.png": 32,
        "app_icon_64.png": 64,
        "app_icon_128.png": 128,
        "app_icon_256.png": 256,
        "app_icon_512.png": 512,
        "app_icon_1024.png": 1024,
    }
    for name, px in macos_sizes.items():
        save(compose(px, mark), macos / name)

    # Windows .ico (multi-resolution).
    ico_path = ROOT / "windows" / "runner" / "resources" / "app_icon.ico"
    ico_img = compose(256, mark)
    ico_img.save(
        ico_path,
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )

    # Web icons and favicon.
    web = ROOT / "web"
    save(compose(192, mark), web / "icons" / "Icon-192.png")
    save(compose(512, mark), web / "icons" / "Icon-512.png")
    save(compose(192, mark), web / "icons" / "Icon-maskable-192.png")
    save(compose(512, mark), web / "icons" / "Icon-maskable-512.png")
    save(compose(64, mark), web / "favicon.png")

    print(f"brand icons rendered from {MARK_SVG.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
