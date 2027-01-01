#!/usr/bin/env python3
"""Draws the app icon for all platforms. Needs rsvg-convert and ImageMagick.

Usage: tool/art/make_icons.py
"""
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "app"
RES = APP / "android/app/src/main/res"

DEFS = """
<defs>
 <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#0B1230"/><stop offset=".55" stop-color="#2B2A63"/>
  <stop offset="1" stop-color="#A8527A"/></linearGradient>
 <radialGradient id="glow"><stop offset="0" stop-color="#FFE3A0" stop-opacity=".9"/>
  <stop offset="1" stop-color="#FF9A5A" stop-opacity="0"/></radialGradient>
 <linearGradient id="fire" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#FFFFFF"/><stop offset=".3" stop-color="#8CD0FF"/>
  <stop offset="1" stop-color="#4DA3FF" stop-opacity="0"/></linearGradient>
</defs>"""
STARS = "".join(
    f'<circle cx="{x}" cy="{y}" r="{r}" fill="#DCE8FF"/>'
    for x, y, r in [(26, 30, .9), (37, 23, .6), (82, 27, .9), (74, 21, .5), (23, 46, .6),
                    (86, 42, .6), (12, 20, .8), (97, 14, .8), (54, 9, .7), (8, 62, .6)])
BACK = f"""
<rect width="108" height="108" fill="url(#sky)"/>{STARS}
<circle cx="54" cy="50" r="42" fill="url(#glow)"/>
<circle cx="54" cy="50" r="23" fill="#F6C667"/>"""
# A fighter seen from above: one half lies in the light.
LEFT = "M54 27 L48.5 47 L32 65 L32 70 L47 65.5 L50 70 L54 68 Z"
RIGHT = "M54 27 L59.5 47 L76 65 L76 70 L61 65.5 L58 70 L54 68 Z"
FRONT = f"""
<path d="M0 80 Q54 62 108 80 V108 H0 Z" fill="#2F6FB5"/>
<path d="M0 87 Q54 69 108 87 V108 H0 Z" fill="#1C4A86"/>
<g transform="rotate(28 54 50)">
 <path d="M50.5 69 L57.5 69 L54 89 Z" fill="url(#fire)"/>
 <path d="{LEFT}" fill="#F2F6FF"/><path d="{RIGHT}" fill="#24386B"/>
 <path d="M54 40 L51.6 50 L54 54 Z" fill="#4DA3FF"/><path d="M54 40 L56.4 50 L54 54 Z" fill="#2B6CB0"/>
</g>"""
MONO = f"""
<g transform="translate(0 -3) rotate(28 54 50)"><path d="{LEFT} {RIGHT}" fill="#fff"/></g>
<path d="M30 83 Q54 75 78 83" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round"/>"""


def svg(body, box="0 0 108 108", clip=""):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{DEFS}{clip}{body}</svg>'


def png(source, size, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(target)],
                   input=source.encode(), check=True)


full = svg(BACK + FRONT, "18 18 72 72")
rounded = svg(
    f'<g clip-path="url(#r)">{BACK}{FRONT}</g>', "15 15 78 78",
    '<clipPath id="r"><rect x="18" y="18" width="72" height="72" rx="15"/></clipPath>')
Path(__file__).with_name("icon.svg").write_text(rounded)

for name, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
    folder = RES / f"mipmap-{name}"
    png(rounded, int(48 * scale), folder / "ic_launcher.png")
    png(svg(BACK), int(108 * scale), folder / "ic_launcher_background.png")
    png(svg(FRONT), int(108 * scale), folder / "ic_launcher_foreground.png")
    png(svg(MONO), int(108 * scale), folder / "ic_launcher_monochrome.png")
adaptive = RES / "mipmap-anydpi-v26/ic_launcher.xml"
adaptive.parent.mkdir(exist_ok=True)
adaptive.write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
""")

web = APP / "web"
png(rounded, 32, web / "favicon.png")
for size in (192, 512):
    png(rounded, size, web / f"icons/Icon-{size}.png")
    png(svg(BACK + FRONT, "9 9 90 90"), size, web / f"icons/Icon-maskable-{size}.png")
for language in ("de-DE", "en-US"):
    png(rounded, 512, ROOT / f"fastlane/metadata/android/{language}/images/icon.png")

sizes = [16, 32, 48, 256]
files = [ROOT / f"build/icon-{s}.png" for s in sizes]
for s, f in zip(sizes, files):
    png(rounded, s, f)
subprocess.run(["magick", *map(str, files), str(APP / "windows/runner/resources/app_icon.ico")], check=True)
for f in files:
    f.unlink()
