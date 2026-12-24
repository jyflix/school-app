#!/usr/bin/env python3
"""Draws the Sundial app icon and writes every file Android, iOS and web need.

Run it from the project folder after changing a shape or colour:

    pip install pillow
    python3 tool/make_icons.py

The drawing uses Android's 108 unit icon canvas. Launchers show the middle 72
units, so that part is what iOS and the web get.
"""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"

SKY = "#858DD4"
BANDS = [("#C99BC4", 50), ("#F9B9A2", 35), ("#FFD9A6", 24), ("#FFF0B8", 15.5)]
SUN, SUN_RADIUS = "#FFB02E", 11.5
HILL = "#1F5FE0"
HILL_TOP = 68

# The day: three stretches along the sun's path, the last still to come.
PATH_CENTRE, PATH_RADIUS, PATH_WIDTH = (54, 69), 27.5, 5.4
SUN_AT = 56
STRETCHES = [(172, 128, 1), (112, 68, 1), (52, 8, 0.6)]


def on_path(degrees):
    a = math.radians(degrees)
    return (
        PATH_CENTRE[0] + PATH_RADIUS * math.cos(a),
        PATH_CENTRE[1] - PATH_RADIUS * math.sin(a),
    )


SUN_CENTRE = on_path(SUN_AT)


def hill_points(steps=80):
    """The hill's edge, then round the bottom."""
    top = []
    for i in range(steps + 1):
        t = i / steps
        y = (1 - t) ** 2 * (HILL_TOP + 6) + 2 * t * (1 - t) * (HILL_TOP - 6) + t**2 * (HILL_TOP + 6)
        top.append((108 * t, y))
    return top + [(108, 108), (0, 108)]


def draw(size, start=18, span=72):
    """The icon at [size] pixels, drawn four times larger and scaled down."""
    big = size * 4
    k = big / span

    def at(x, y):
        return ((x - start) * k, (y - start) * k)

    def circle(d, centre, radius, fill):
        x, y = centre
        d.ellipse([at(x - radius, y - radius), at(x + radius, y + radius)], fill=fill)

    image = Image.new("RGBA", (big, big), SKY)
    d = ImageDraw.Draw(image)
    for colour, radius in BANDS:
        circle(d, SUN_CENTRE, radius, colour)
    for begin, end, strength in STRETCHES:
        layer = Image.new("L", (big, big), 0)
        pen = ImageDraw.Draw(layer)
        steps = 60
        for i in range(steps + 1):
            circle(pen, on_path(begin + (end - begin) * i / steps), PATH_WIDTH / 2, 255)
        image.paste("white", mask=layer.point(lambda v, s=strength: int(v * s)))
    circle(d, SUN_CENTRE, SUN_RADIUS, SUN)
    d.polygon([at(x, y) for x, y in hill_points()], fill=HILL)
    return image.resize((size, size), Image.LANCZOS)


def rounded(size, corner=0.22):
    """The icon with see-through corners, for places that do not mask it."""
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size * 4 - 1, size * 4 - 1], radius=size * 4 * corner, fill=255
    )
    image = draw(size)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


def save(image, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)


# Android vectors -------------------------------------------------------------


def n(value):
    return f"{value:.2f}".rstrip("0").rstrip(".")


def circle_path(centre, radius):
    x, y = centre
    return (
        f"M{n(x - radius)},{n(y)}a{n(radius)},{n(radius)} 0 1,1 {n(radius * 2)},0"
        f"a{n(radius)},{n(radius)} 0 1,1 {n(-radius * 2)},0z"
    )


def arc_path(begin, end):
    (x0, y0), (x1, y1) = on_path(begin), on_path(end)
    r = n(PATH_RADIUS)
    return f"M{n(x0)},{n(y0)}A{r},{r} 0 0,1 {n(x1)},{n(y1)}"


HILL_PATH = f"M0,{HILL_TOP + 6}Q54,{HILL_TOP - 6} 108,{HILL_TOP + 6}V108H0z"


def fill(data, colour):
    return f'    <path\n        android:fillColor="{colour}"\n        android:pathData="{data}" />\n'


def stroke(data, colour, strength=1):
    faded = f'        android:strokeAlpha="{strength}"\n' if strength != 1 else ""
    return (
        f'    <path\n        android:strokeColor="{colour}"\n{faded}'
        f'        android:strokeWidth="{PATH_WIDTH}"\n        android:strokeLineCap="round"\n'
        f'        android:pathData="{data}" />\n'
    )


def vector(name, body):
    path = RES / "drawable" / f"{name}.xml"
    path.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Made by tool/make_icons.py -->\n"
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp"\n    android:height="108dp"\n'
        '    android:viewportWidth="108"\n    android:viewportHeight="108">\n'
        f"{body}</vector>\n"
    )


def android():
    sky = fill("M0,0h108v108h-108z", SKY)
    sky += "".join(fill(circle_path(SUN_CENTRE, r), c) for c, r in BANDS)
    sky += "".join(stroke(arc_path(b, e), "#FFFFFF", s) for b, e, s in STRETCHES)
    sky += fill(circle_path(SUN_CENTRE, SUN_RADIUS), SUN)
    vector("ic_launcher_background", sky)
    vector("ic_launcher_foreground", fill(HILL_PATH, HILL))

    # One colour, for launchers that tint icons. The path stops short of the sun.
    clear = math.degrees((SUN_RADIUS + PATH_WIDTH / 2 + 2.5) / PATH_RADIUS)
    plain = "".join(
        stroke(arc_path(b, e), "#FFFFFF")
        for b, e in [
            (172, 128),
            (112, SUN_AT + clear),
            (SUN_AT - clear, 8),
        ]
        if b > e
    )
    plain += fill(circle_path(SUN_CENTRE, SUN_RADIUS), "#FFFFFF")
    plain += fill(HILL_PATH, "#FFFFFF")
    vector("ic_launcher_monochrome", plain)

    adaptive = RES / "mipmap-anydpi-v26" / "ic_launcher.xml"
    adaptive.parent.mkdir(parents=True, exist_ok=True)
    adaptive.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@drawable/ic_launcher_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
        "</adaptive-icon>\n"
    )
    for density, size in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
        save(rounded(size), RES / f"mipmap-{density}" / "ic_launcher.png")


def ios():
    folder = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    master = draw(1024).convert("RGB")
    for entry in json.loads((folder / "Contents.json").read_text())["images"]:
        size = round(float(entry["size"].split("x")[0]) * int(entry["scale"][0]))
        save(master.resize((size, size), Image.LANCZOS), folder / entry["filename"])


def web():
    for size in (192, 512):
        save(rounded(size), ROOT / f"web/icons/Icon-{size}.png")
        save(draw(size).convert("RGB"), ROOT / f"web/icons/Icon-maskable-{size}.png")
    save(rounded(64), ROOT / "web/favicon.png")


if __name__ == "__main__":
    android()
    ios()
    web()
    print("Icons written for Android, iOS and web.")
