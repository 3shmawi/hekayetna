#!/usr/bin/env python3
"""Hekayetna app icon: the single source of truth for every icon and splash file.

The mark "ح بتحكي" (the letter is telling): a custom monoline ح (first letter of
حكايتنا) in surface white on olive, with two terracotta echo arcs leaving
its open bowl. Geometry lives here once; every SVG, PNG, Android vector
drawable and iOS asset is generated from it.

Run from the repo root:
    python3 tool/brand/build_icons.py

Needs: python3 with skia-python (stroke -> outline), fonttools (DEV/STG
text -> outlines) and Pillow; node with playwright + its Chromium (rasterise).
Outputs are committed, so this only has to run when the design changes.
Rationale and rules: docs/brand/app_icon.md.
"""

from __future__ import annotations

import json
import math
import re
import subprocess
import sys
from pathlib import Path

import skia
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs/brand/icon"
BUILD = ROOT / "build/brand"

# --- Brand colours (lib/core/theme/app_colors.dart) ------------------------
OLIVE = "#3F6B5C"
OLIVE_DARK_MODE = "#8DB8A6"
OLIVE_DEEP = "#2F5246"
SAND = "#F6F1E7"
SURFACE = "#FFFDF8"
INK = "#25211D"
TERRACOTTA = "#9C4A21"  # voice, on light surfaces
TERRACOTTA_DARK_MODE = "#E08A5C"  # voice, on dark surfaces (olive counts)
SPLASH_DARK = "#171512"
# Background: olive with a gentle vertical gradient, +/-4.5% HSL lightness.
BG_TOP = "#487968"
BG_BOTTOM = "#365D50"

# --- Master geometry (local units, 1 unit = 1 px on the 1024 icon) ---------
# ح as one monoline stroke: tooth -> head -> turn -> diagonal -> bowl -> tail.
LETTER = (
    "M110,122 C112,86 134,64 170,64 L386,64 "  # tooth + head, ending in a pen-turn
    "C300,118 236,166 180,214 "  # diagonal sweeping back into the bowl
    "C96,286 30,364 30,462 C30,556 118,602 240,602 "  # bowl: circle r214 @ (244,388)
    "C330,602 400,590 446,566"  # tail, lifting toward the voice
)
LETTER_WEIGHT = 84
# Two echo arcs share one centre O, the "mouth" of the bowl.
VOICE_O = (288, 388)
VOICE_ARCS = ((184, -35, 19), (292, -32, 19))  # radius, start deg, end deg
VOICE_WEIGHT = 64
# Bounding box of the stroked mark (measured), and its centre.
MARK_BBOX = (-12, 22, 612, 644)
MARK_C = (300, 333)
# Optical placement on the 1024 icon: a touch right of centre (the letter
# carries the weight on the left) and a touch above (optical centre).
ICON_C = (518, 508)
ICON_SCALE = 1.0
# Android adaptive: the farthest ink from MARK_C is 361 units; the 66 dp safe
# circle on a 108 dp canvas is radius 313 on 1024 (we use 361 * 0.74 = 267).
# The mark is then 624 * 0.74 / 1024 * 108 = 48.7 dp wide: Android asks for a
# logo of 48-66 dp, and launchers show only the middle 72 dp, so the lower end
# keeps the same air around the mark as on iOS.
ANDROID_SCALE = 0.74
SPLASH_SCALE = 0.72


def arc_d(r: float, a0: float, a1: float) -> str:
    cx, cy = VOICE_O
    p0 = (cx + r * math.cos(math.radians(a0)), cy + r * math.sin(math.radians(a0)))
    p1 = (cx + r * math.cos(math.radians(a1)), cy + r * math.sin(math.radians(a1)))
    return f"M{p0[0]:.1f},{p0[1]:.1f} A{r},{r} 0 0 1 {p1[0]:.1f},{p1[1]:.1f}"


VOICE = [arc_d(*a) for a in VOICE_ARCS]


# --- Stroke -> filled outline (so layers import cleanly into Icon Composer,
#     Figma and Android vector drawables) ----------------------------------
def _parse(d: str) -> skia.Path:
    p = skia.Path()
    toks = re.findall(r"[MLCA]|-?\d+\.?\d*", d)
    i, cmd = 0, None
    nums = lambda n: [float(t) for t in toks[i : i + n]]  # noqa: E731
    while i < len(toks):
        if toks[i] in "MLCA":
            cmd = toks[i]
            i += 1
        if cmd == "M":
            x, y = nums(2); p.moveTo(x, y); i += 2; cmd = "L"  # noqa: E702
        elif cmd == "L":
            x, y = nums(2); p.lineTo(x, y); i += 2  # noqa: E702
        elif cmd == "C":
            p.cubicTo(*nums(6)); i += 6  # noqa: E702
        elif cmd == "A":
            rx, ry, rot, large, sweep, x, y = nums(7)
            p.arcTo(
                rx, ry, rot,
                skia.Path.ArcSize.kLarge_ArcSize if large else skia.Path.ArcSize.kSmall_ArcSize,
                skia.PathDirection.kCW if sweep else skia.PathDirection.kCCW,
                x, y,
            )
            i += 7
    return p


def outline(d: str, weight: float, matrix: skia.Matrix | None = None) -> str:
    """Round-capped, round-joined stroke of `d` as a filled SVG path."""
    paint = skia.Paint(
        Style=skia.Paint.kStroke_Style,
        StrokeWidth=weight,
        StrokeCap=skia.Paint.kRound_Cap,
        StrokeJoin=skia.Paint.kRound_Join,
    )
    filled = skia.Path()
    paint.getFillPath(_parse(d), filled, None, 4.0)
    filled = skia.Simplify(filled)
    if matrix is not None:
        filled.transform(matrix)
    out = []
    f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")  # noqa: E731
    it = skia.Path.Iter(filled, False)
    while True:
        verb, pts = it.next()
        if verb == skia.Path.Verb.kDone_Verb:
            break
        if verb == skia.Path.Verb.kMove_Verb:
            out.append(f"M{f(pts[0].x())},{f(pts[0].y())}")
        elif verb == skia.Path.Verb.kLine_Verb:
            out.append(f"L{f(pts[1].x())},{f(pts[1].y())}")
        elif verb == skia.Path.Verb.kQuad_Verb:
            out.append(f"Q{f(pts[1].x())},{f(pts[1].y())} {f(pts[2].x())},{f(pts[2].y())}")
        elif verb == skia.Path.Verb.kCubic_Verb:
            out.append(
                "C" + " ".join(f"{f(q.x())},{f(q.y())}" for q in pts[1:4])
            )
        elif verb == skia.Path.Verb.kConic_Verb:
            q = skia.Path.ConvertConicToQuads(pts[0], pts[1], pts[2], it.conicWeight(), 3)
            for k in range(1, len(q) - 1, 2):
                out.append(f"Q{f(q[k].x())},{f(q[k].y())} {f(q[k + 1].x())},{f(q[k + 1].y())}")
        elif verb == skia.Path.Verb.kClose_Verb:
            out.append("Z")
    return "".join(out)


def placement(cx: float, cy: float, s: float) -> skia.Matrix:
    """Mark centre MARK_C -> (cx, cy), scaled by s."""
    m = skia.Matrix()
    m.setScale(s, s)
    m.postTranslate(cx - s * MARK_C[0], cy - s * MARK_C[1])
    return m


def mark_paths(cx: float, cy: float, s: float) -> tuple[str, str]:
    m = placement(cx, cy, s)
    letter = outline(LETTER, LETTER_WEIGHT, m)
    voice = "".join(outline(v, VOICE_WEIGHT, m) for v in VOICE)
    return letter, voice


# --- Text (DEV / STG) as outlines from Inter Bold ----------------------------
_INTER = TTFont(str(ROOT / "assets/fonts/Inter/Inter-700.ttf"))


def text_path(text: str, size: float, cx: float, cy: float, tracking: float = 0.06) -> str:
    gs = _INTER.getGlyphSet()
    cmap = _INTER.getBestCmap()
    upm = _INTER["head"].unitsPerEm
    cap = _INTER["OS/2"].sCapHeight
    k = size / upm
    names = [cmap[ord(c)] for c in text]
    adv = [gs[n].width for n in names]
    total = sum(adv) + tracking * upm * (len(names) - 1)
    x0 = cx - total * k / 2
    base = cy + cap * k / 2
    pen = SVGPathPen(gs)
    x = 0.0
    for n, a in zip(names, adv):
        gs[n].draw(TransformPen(pen, (k, 0, 0, -k, x0 + x * k, base)))
        x += a + tracking * upm
    return pen.getCommands()


# --- SVG builders ------------------------------------------------------------
def svg(body: str, size: int = 1024, defs: str = "") -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
        f'viewBox="0 0 {size} {size}">{defs}{body}</svg>\n'
    )


GRAD = (
    '<defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">'
    f'<stop offset="0" stop-color="{BG_TOP}"/><stop offset="1" stop-color="{BG_BOTTOM}"/>'
    "</linearGradient></defs>"
)
BG_RECT = '<rect width="1024" height="1024" fill="url(#bg)"/>'


def mark_svg(letter_c: str, voice_c: str, cx=ICON_C[0], cy=ICON_C[1], s=ICON_SCALE) -> str:
    letter, voice = mark_paths(cx, cy, s)
    return (
        f'<path id="letter" d="{letter}" fill="{letter_c}"/>'
        f'<path id="voice" d="{voice}" fill="{voice_c}"/>'
    )


def corner_band(label: str, fill: str, ink: str) -> str:
    """Diagonal band across the bottom-start corner (clear of the mark)."""
    band = '<path d="M0,628 L396,1024 L246,1024 L0,778 Z" fill="{}"/>'.format(fill)
    # Text sits on the band's centre line, inside the iOS corner mask.
    t = text_path(label, 74, 0, 0, tracking=0.08)
    text = (
        f'<g transform="translate(168,872) rotate(45)">'
        f'<path d="{t}" fill="{ink}"/></g>'
    )
    return band + text


FLAVOURS = {
    "dev": ("DEV", INK, SURFACE),
    "staging": ("STG", SAND, OLIVE_DEEP),
}


def icon_default() -> str:
    return svg(BG_RECT + mark_svg(SURFACE, TERRACOTTA_DARK_MODE), defs=GRAD)


def icon_flavour(flavour: str) -> str:
    label, fill, ink = FLAVOURS[flavour]
    return svg(
        BG_RECT + mark_svg(SURFACE, TERRACOTTA_DARK_MODE) + corner_band(label, fill, ink),
        defs=GRAD,
    )


def icon_dark() -> str:
    # iOS dark: transparent background (the system draws the dark backdrop).
    return svg(mark_svg(OLIVE_DARK_MODE, TERRACOTTA_DARK_MODE))


def icon_tinted() -> str:
    # iOS tinted: grayscale; letter full white, voice one step down.
    return svg('<rect width="1024" height="1024" fill="#000"/>' + mark_svg("#FFFFFF", "#B4B4B4"))


def splash(dark: bool, size: int) -> str:
    # Same mark size in both canvases (flutter_native_splash reads them as
    # @4x): 768 px -> 192 dp legacy/iOS image, 1152 px -> 288 dp Android 12
    # icon whose visible circle is 768 px; the mark's farthest ink is
    # 361 * 0.72 = 260 px from its centre, well inside that circle.
    c = size / 2
    return svg(
        mark_svg(
            OLIVE_DARK_MODE if dark else OLIVE,
            TERRACOTTA_DARK_MODE if dark else TERRACOTTA,
            c, c, SPLASH_SCALE,
        ),
        size=size,
    )


def android_fg(flavour: str | None = None) -> str:
    if flavour is None:
        return svg(mark_svg(SURFACE, TERRACOTTA_DARK_MODE, 512, 512, ANDROID_SCALE))
    label, fill, ink = FLAVOURS[flavour]
    pill_w, pill_h, py = 236, 86, 770
    pill = (
        f'<rect x="{512 - pill_w / 2}" y="{py - pill_h / 2}" width="{pill_w}" height="{pill_h}" '
        f'rx="{pill_h / 2}" fill="{fill}"/><path d="{text_path(label, 58, 512, py)}" fill="{ink}"/>'
    )
    return svg(mark_svg(SURFACE, TERRACOTTA_DARK_MODE, 512, 456, ANDROID_SCALE * 0.84) + pill)


def construction() -> str:
    """Master with construction lines (open in a browser or Figma)."""
    m = placement(*ICON_C, ICON_SCALE)
    tx, ty = m.getTranslateX(), m.getTranslateY()
    g = []
    blue = "#7FD3FF"
    # 64 px module grid + axes
    for v in range(64, 1024, 64):
        g.append(f'<path d="M{v},0V1024M0,{v}H1024" stroke="#FFFFFF" stroke-opacity=".08" stroke-width="1"/>')
    g.append('<path d="M512,0V1024M0,512H1024" stroke="#FFFFFF" stroke-opacity=".35" stroke-width="1.5" stroke-dasharray="6 6"/>')
    # Keylines: 80% content circle, Android 66/108 safe circle (as on 1024)
    g.append(f'<circle cx="512" cy="512" r="{1024 * 0.4:.0f}" fill="none" stroke="{blue}" stroke-opacity=".5" stroke-width="2"/>')
    g.append('<circle cx="512" cy="512" r="313" fill="none" stroke="#FFD27F" stroke-opacity=".6" stroke-width="2" stroke-dasharray="10 8"/>')
    # Mark bbox
    x0, y0, x1, y1 = MARK_BBOX
    g.append(
        f'<rect x="{tx + x0}" y="{ty + y0}" width="{x1 - x0}" height="{y1 - y0}" fill="none" '
        f'stroke="{blue}" stroke-width="1.5" stroke-dasharray="4 6"/>'
    )
    tr = f'transform="translate({tx},{ty})"'
    # Skeleton (pen path) of the letter and the arcs
    g.append(f'<g {tr} fill="none" stroke="{blue}" stroke-width="3">'
             f'<path d="{LETTER}"/>' + "".join(f'<path d="{v}"/>' for v in VOICE) + "</g>")
    # Voice centre O and radii
    ox, oy = VOICE_O
    g.append(f'<g {tr} stroke="#FFD27F" stroke-width="2" fill="none">')
    for r, a0, a1 in VOICE_ARCS:
        for a in (a0, a1):
            g.append(f'<path d="M{ox},{oy} L{ox + r * math.cos(math.radians(a)):.1f},{oy + r * math.sin(math.radians(a)):.1f}" stroke-dasharray="4 5"/>')
    g.append(f'<circle cx="{ox}" cy="{oy}" r="7" fill="#FFD27F"/></g>')
    # Bowl construction: the bowl follows a circle of r=214 around (244,388)
    g.append(f'<circle {tr} cx="244" cy="388" r="214" fill="none" stroke="{blue}" stroke-opacity=".45" stroke-width="1.5" stroke-dasharray="3 5"/>')
    # Head line, baseline of bowl
    g.append(f'<path {tr} d="M-60,64H520M-60,602H520" stroke="{blue}" stroke-opacity=".6" stroke-width="1.5"/>')
    labels = [
        (tx + 70, ty + 40, "head line"),
        (tx + 70, ty + 680, "bowl base"),
        (tx + ox - 30, ty + oy + 34, "O"),
        (40, 1000, "letter weight 84 · voice weight 64 · gap ≥ 44 · keylines: 80% circle (blue), Android safe zone 66/108 (gold)"),
    ]
    for x, y, t in labels:
        g.append(f'<text x="{x}" y="{y}" fill="#FFFFFF" fill-opacity=".85" font-family="Inter, sans-serif" font-size="18">{t}</text>')
    body = BG_RECT + mark_svg(SURFACE, TERRACOTTA_DARK_MODE).replace('fill="', 'fill-opacity=".9" fill="', 2) + "".join(g)
    return svg(body, defs=GRAD)


# --- Android vector drawables -----------------------------------------------
def vector(paths: list[tuple[str, str]], size_dp: int = 108, viewport: int = 1024) -> str:
    items = "\n".join(
        f'    <path android:fillColor="{c}" android:pathData="{d}" />' for d, c in paths
    )
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Generated by tool/brand/build_icons.py; do not edit by hand. -->\n"
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        f'    android:width="{size_dp}dp" android:height="{size_dp}dp"\n'
        f'    android:viewportWidth="{viewport}" android:viewportHeight="{viewport}">\n'
        f"{items}\n</vector>\n"
    )


def android_background_xml() -> str:
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Generated by tool/brand/build_icons.py; do not edit by hand. -->\n"
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    xmlns:aapt="http://schemas.android.com/aapt"\n'
        '    android:width="108dp" android:height="108dp"\n'
        '    android:viewportWidth="108" android:viewportHeight="108">\n'
        '    <path android:pathData="M0,0h108v108h-108z">\n'
        '        <aapt:attr name="android:fillColor">\n'
        '            <gradient android:type="linear"\n'
        '                android:startX="54" android:startY="0"\n'
        '                android:endX="54" android:endY="108"\n'
        f'                android:startColor="{BG_TOP}" android:endColor="{BG_BOTTOM}" />\n'
        "        </aapt:attr>\n    </path>\n</vector>\n"
    )


ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tool/brand/build_icons.py; do not edit by hand. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
"""


def svg_paths(s: str) -> list[tuple[str, str]]:
    """(d, fill) of each <path> in an SVG made by this file."""
    return re.findall(r'<path[^>]* d="([^"]+)" fill="([^"]+)"', s) + [
        (d, f) for f, d in re.findall(r'<path fill="([^"]+)" d="([^"]+)"', s)
    ]


def android_vector_from_svg(s: str, mono: bool = False) -> str:
    paths = []
    # rect pill -> path
    for x, y, w, h, rx, fill in re.findall(
        r'<rect x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="([\d.]+)" rx="([\d.]+)" fill="([^"]+)"', s
    ):
        x, y, w, h, rx = map(float, (x, y, w, h, rx))
        d = (f"M{x + rx},{y}H{x + w - rx}A{rx},{rx} 0 0 1 {x + w - rx},{y + h}"
             f"H{x + rx}A{rx},{rx} 0 0 1 {x + rx},{y}Z")
        paths.append((d, fill))
    paths += svg_paths(s)
    if mono:
        paths = [(d, "#FFFFFFFF") for d, _ in paths]
    return vector(paths)


# --- Raster jobs ---------------------------------------------------------------
def write(path: Path, text: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return path


def rounded_legacy(src_svg: str) -> str:
    """Pre-API-26 launcher icon: rounded square with a small margin."""
    inner = src_svg.split(">", 1)[1].rsplit("</svg>", 1)[0]
    return svg(
        '<defs><clipPath id="r"><rect x="40" y="40" width="944" height="944" rx="200"/></clipPath></defs>'
        f'<g clip-path="url(#r)"><g transform="translate(40,40) scale({944 / 1024})">{inner}</g></g>'
    )


def main() -> None:
    BUILD.mkdir(parents=True, exist_ok=True)
    jobs = []

    def job(svg_path, out, w, transparent=True):
        jobs.append({"svg": str(svg_path), "out": str(out), "w": w, "h": w, "transparent": transparent})

    # Masters and layers (vector deliverables)
    master = write(OUT / "hekayetna-icon.svg", icon_default())
    write(OUT / "hekayetna-icon-construction.svg", construction())
    dark = write(OUT / "hekayetna-icon-dark.svg", icon_dark())
    tinted = write(OUT / "hekayetna-icon-tinted.svg", icon_tinted())
    letter, voice = mark_paths(*ICON_C, ICON_SCALE)
    write(OUT / "icon-composer/0-background.svg", svg(BG_RECT, defs=GRAD))
    write(OUT / "icon-composer/1-letter.svg", svg(f'<path d="{letter}" fill="{SURFACE}"/>'))
    write(OUT / "icon-composer/2-voice.svg", svg(f'<path d="{voice}" fill="{TERRACOTTA_DARK_MODE}"/>'))
    mark_only = write(OUT / "hekayetna-mark.svg", svg(mark_svg(OLIVE, TERRACOTTA, 512, 512, 1.0)))
    flav = {f: write(OUT / f"hekayetna-icon-{f}.svg", icon_flavour(f)) for f in FLAVOURS}
    fg = write(OUT / "android/ic_launcher_foreground.svg", android_fg())
    fg_flav = {f: write(OUT / f"android/ic_launcher_foreground_{f}.svg", android_fg(f)) for f in FLAVOURS}
    write(OUT / "android/ic_launcher_background.svg", svg(BG_RECT, defs=GRAD))
    mono_svg = svg(mark_svg("#FFFFFF", "#FFFFFF", 512, 512, ANDROID_SCALE))
    write(OUT / "android/ic_launcher_monochrome.svg", mono_svg)
    sp = {
        "splash": write(BUILD / "splash.svg", splash(False, 768)),
        "splash_dark": write(BUILD / "splash_dark.svg", splash(True, 768)),
        "splash_android12": write(BUILD / "splash_android12.svg", splash(False, 1152)),
        "splash_android12_dark": write(BUILD / "splash_android12_dark.svg", splash(True, 1152)),
    }
    write(OUT / "splash-mark-light.svg", sp["splash"].read_text())
    write(OUT / "splash-mark-dark.svg", sp["splash_dark"].read_text())

    # iOS (single-size 1024 asset catalogs; Xcode makes the smaller sizes)
    ios = ROOT / "ios/Runner/Assets.xcassets"
    job(master, BUILD / "AppIcon.png", 1024, False)
    job(dark, BUILD / "AppIcon-dark.png", 1024)
    job(tinted, BUILD / "AppIcon-tinted.png", 1024, False)
    for f, p in flav.items():
        job(p, BUILD / f"AppIcon-{f}.png", 1024, False)
    # Branding sources used by docs/design.md
    job(master, BUILD / "icon.png", 1024, False)
    job(fg, BUILD / "icon_foreground.png", 1024)
    job(flav["dev"], BUILD / "icon_dev.png", 1024, False)
    job(flav["staging"], BUILD / "icon_staging.png", 1024, False)
    job(master, OUT / "store/play-icon-512.png", 512, False)
    job(master, OUT / "store/app-store-icon-1024.png", 1024, False)
    for name, p in sp.items():
        job(p, BUILD / f"{name}.png", 1152 if "12" in name else 768)
    # Android legacy launcher PNGs (pre-API 26)
    dens = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    legacy = {
        "prod": write(BUILD / "legacy_prod.svg", rounded_legacy(icon_default())),
        "dev": write(BUILD / "legacy_dev.svg", rounded_legacy(icon_flavour("dev"))),
        "staging": write(BUILD / "legacy_staging.svg", rounded_legacy(icon_flavour("staging"))),
    }
    res = ROOT / "android/app/src"
    for flavour, src in legacy.items():
        for d, px in dens.items():
            job(src, res / flavour / f"res/mipmap-{d}/ic_launcher.png", px)
            if flavour == "prod":
                job(src, res / f"main/res/mipmap-{d}/ic_launcher.png", px)
    # Small-size proofs
    for px in (29, 40, 58, 60, 87, 120, 180):
        job(master, BUILD / f"proof/icon-{px}.png", px, False)

    jobs_file = write(BUILD / "jobs.json", json.dumps(jobs))
    subprocess.run(["node", str(ROOT / "tool/brand/render.js"), str(jobs_file)], check=True)

    # Post-process: App Store icons must have no alpha channel; tinted is grayscale.
    def flatten(src: Path, dst: Path, mode: str = "RGB") -> None:
        dst.parent.mkdir(parents=True, exist_ok=True)
        Image.open(src).convert(mode).save(dst, optimize=True)

    sets = {"AppIcon": "", "AppIcon-prod": "", "AppIcon-dev": "dev", "AppIcon-staging": "staging"}
    for set_name, f in sets.items():
        d = ios / f"{set_name}.appiconset"
        for old in d.glob("*.png"):
            old.unlink()
        images = []
        if f:
            flatten(BUILD / f"AppIcon-{f}.png", d / "AppIcon.png")
            images.append({"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"})
        else:
            flatten(BUILD / "AppIcon.png", d / "AppIcon.png")
            Image.open(BUILD / "AppIcon-dark.png").convert("RGBA").save(d / "AppIcon-dark.png", optimize=True)
            flatten(BUILD / "AppIcon-tinted.png", d / "AppIcon-tinted.png", "L")
            images += [
                {"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
                {"appearances": [{"appearance": "luminosity", "value": "dark"}],
                 "filename": "AppIcon-dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
                {"appearances": [{"appearance": "luminosity", "value": "tinted"}],
                 "filename": "AppIcon-tinted.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            ]
        write(d / "Contents.json", json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

    # Android adaptive (API 26+): vectors, so every density is crisp.
    main_res = res / "main/res"
    write(main_res / "mipmap-anydpi-v26/ic_launcher.xml", ADAPTIVE_XML)
    write(main_res / "drawable/ic_launcher_background.xml", android_background_xml())
    write(main_res / "drawable/ic_launcher_foreground.xml", android_vector_from_svg(fg.read_text()))
    write(main_res / "drawable/ic_launcher_monochrome.xml", android_vector_from_svg(mono_svg, mono=True))
    for f, p in fg_flav.items():
        write(res / f / "res/drawable/ic_launcher_foreground.xml", android_vector_from_svg(p.read_text()))

    # Branding sources + splash images
    br = ROOT / "assets/branding"
    flatten(BUILD / "icon.png", br / "icon.png")
    flatten(BUILD / "icon_dev.png", br / "icon_dev.png")
    flatten(BUILD / "icon_staging.png", br / "icon_staging.png")
    Image.open(BUILD / "icon_foreground.png").save(br / "icon_foreground.png", optimize=True)
    for name in sp:
        Image.open(BUILD / f"{name}.png").save(br / f"{name}.png", optimize=True)
    # Play Store: 32-bit PNG, sRGB, opaque, < 1 MB
    play = OUT / "store/play-icon-512.png"
    Image.open(play).convert("RGBA").save(play, optimize=True)
    flatten(OUT / "store/app-store-icon-1024.png", OUT / "store/app-store-icon-1024.png")
    print("ok:", len(jobs), "rasters")


if __name__ == "__main__":
    sys.exit(main())
