#!/usr/bin/env python3
"""Previews of the Hekayetna icon in context (docs/brand/icon/previews/).

Home screens (iOS light/dark, Android light/dark + themed) at real point
sizes, rendered @2x, next to simplified stand-ins for WhatsApp, Voice
Memos, Spotify and Podcasts (their colours only, to test contrast; not
their artwork), plus App Store / Play Store listing mock-ups and the
six-concept exploration board.

Run after build_icons.py:  python3 tool/brand/build_previews.py
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tool/brand"))
import build_icons as B  # noqa: E402

ICON = ROOT / "docs/brand/icon"
OUT = ICON / "previews"
BUILD = ROOT / "build/brand/previews"
FONT_DIR = ROOT / "assets/fonts"

U = lambda p: "file://" + str(p)  # noqa: E731

FONTS = f"""
@font-face{{font-family:Inter;font-weight:400;src:url({U(FONT_DIR / 'Inter/Inter-400.ttf')})}}
@font-face{{font-family:Inter;font-weight:600;src:url({U(FONT_DIR / 'Inter/Inter-600.ttf')})}}
@font-face{{font-family:Inter;font-weight:700;src:url({U(FONT_DIR / 'Inter/Inter-700.ttf')})}}
@font-face{{font-family:Cairo;font-weight:700;src:url({U(FONT_DIR / 'Cairo/Cairo-700.ttf')})}}
*{{box-sizing:border-box}} body{{margin:0;font-family:Inter,Cairo,sans-serif}}
"""

# Simplified stand-ins (colour + a basic glyph), drawn here, not copied.
STANDINS = {
    "WhatsApp": '<rect width="100" height="100" fill="#25D366"/><path d="M50,22a27,27 0 1 1-13.5,50.4L24,76l3.8-12A27,27 0 0 1 50,22z" fill="none" stroke="#fff" stroke-width="5.5" stroke-linejoin="round"/>',
    "Voice Memos": '<rect width="100" height="100" fill="{vm_bg}"/>' + "".join(
        f'<rect x="{18 + i * 8}" y="{50 - h / 2}" width="4.5" height="{h}" rx="2.2" fill="#FF3B30"/>'
        for i, h in enumerate([10, 22, 34, 18, 44, 26, 14, 30, 8])
    ),
    "Spotify": '<rect width="100" height="100" fill="#121212"/><circle cx="50" cy="50" r="30" fill="#1ED760"/>'
    '<path d="M33,42q18-6 35,3M35,51q15-5 29,2M37,59q12-3 23,2" fill="none" stroke="#121212" stroke-width="4.5" stroke-linecap="round"/>',
    "Podcasts": '<defs><linearGradient id="pg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#D56DFB"/><stop offset="1" stop-color="#8325C4"/></linearGradient></defs>'
    '<rect width="100" height="100" fill="url(#pg)"/><circle cx="50" cy="44" r="9" fill="#fff"/><path d="M45,58h10l-2,22h-6z" fill="#fff"/>'
    '<path d="M31,62a24,24 0 1 1 38,0M38,56a15,15 0 1 1 24,0" fill="none" stroke="#fff" stroke-width="4.5" stroke-linecap="round"/>',
    "Messages": '<rect width="100" height="100" fill="#34C759"/><ellipse cx="50" cy="48" rx="28" ry="23" fill="#fff"/><path d="M30,62l-4,12 14-7z" fill="#fff"/>',
    "Camera": '<rect width="100" height="100" fill="{cam_bg}"/><rect x="22" y="33" width="56" height="38" rx="8" fill="{cam_fg}"/><circle cx="50" cy="52" r="11" fill="{cam_bg}"/>',
    "Calendar": '<rect width="100" height="100" fill="{cal_bg}"/><text x="50" y="34" font-size="13" font-family="Inter" font-weight="600" fill="#FF3B30" text-anchor="middle">WED</text><text x="50" y="74" font-size="38" font-family="Inter" font-weight="400" fill="{cal_fg}" text-anchor="middle">2</text>',
    "Photos": '<rect width="100" height="100" fill="{cal_bg}"/>' + "".join(
        f'<ellipse cx="50" cy="31" rx="9" ry="17" fill="{c}" opacity=".85" transform="rotate({a} 50 50)"/>'
        for a, c in zip(range(0, 360, 45), ["#FFB700", "#FF8A00", "#FF3B30", "#D63AA9", "#7B61FF", "#2F80ED", "#34C759", "#B4D335"])
    ),
}


def standin(name: str, dark: bool) -> str:
    fill = {
        "vm_bg": "#1C1C1E" if dark else "#FFFFFF",
        "cam_bg": "#3A3A3C" if dark else "#D1D1D6",
        "cam_fg": "#8E8E93" if dark else "#3A3A3C",
        "cal_bg": "#1C1C1E" if dark else "#FFFFFF",
        "cal_fg": "#FFFFFF" if dark else "#1C1C1E",
    }
    body = STANDINS[name]
    for k, v in fill.items():
        body = body.replace("{" + k + "}", v)
    return f'<svg viewBox="0 0 100 100" width="100%" height="100%">{body}</svg>'


def ios_home(dark: bool) -> str:
    wall = (
        "radial-gradient(120% 80% at 20% 10%,#3B4A57 0%,#14181D 60%,#07090B 100%)"
        if dark
        else "radial-gradient(120% 80% at 20% 10%,#FCE9D6 0%,#E9D7E8 45%,#C9D9EC 100%)"
    )
    me = ICON / ("hekayetna-icon.svg")
    me_dark = ICON / "hekayetna-icon-dark.svg"
    names = ["Messages", "Calendar", "Photos", "Camera", "WhatsApp", "Hekayetna", "Voice Memos", "Spotify", "Podcasts"]
    cells = ""
    for n in names:
        if n == "Hekayetna":
            if dark:  # dark appearance: system backdrop + our transparent dark art
                art = f'<div style="width:100%;height:100%;background:linear-gradient(#2C2C2E,#141416)"><img src="{U(me_dark)}" style="width:100%;height:100%"></div>'
            else:
                art = f'<img src="{U(me)}" style="width:100%;height:100%">'
            label = "Hekayetna"
        else:
            art, label = standin(n, dark), n
        cells += (
            f'<div class="app"><div class="ic">{art}</div><div class="lb">{label}</div></div>'
        )
    return f"""<html><head><style>{FONTS}
    .phone{{width:390px;height:520px;background:{wall};padding:70px 27px 0;}}
    .grid{{display:grid;grid-template-columns:repeat(4,60px);column-gap:28px;row-gap:26px}}
    .app{{display:flex;flex-direction:column;align-items:center;gap:5px}}
    .ic{{width:60px;height:60px;border-radius:13.4px;overflow:hidden;box-shadow:0 1px 3px rgba(0,0,0,.12)}}
    .lb{{font-size:12px;color:{'#fff' if dark else '#1C1C1E'};text-shadow:{'0 1px 2px rgba(0,0,0,.5)' if dark else 'none'};white-space:nowrap}}
    .clock{{position:absolute;top:18px;left:38px;font-weight:600;font-size:16px;color:{'#fff' if dark else '#1C1C1E'}}}
    </style></head><body><div class="phone" style="position:relative"><div class="clock">9:41</div><div class="grid">{cells}</div></div></body></html>"""


def android_home(dark: bool, themed: bool = False) -> str:
    wall = "linear-gradient(160deg,#20262B,#0D1012)" if dark else "linear-gradient(160deg,#F3EDE2,#DCE6EA)"
    bg, fg, mono = (ICON / "android/ic_launcher_background.svg", ICON / "android/ic_launcher_foreground.svg",
                    ICON / "android/ic_launcher_monochrome.svg")
    names = ["WhatsApp", "Hekayetna", "Voice Memos", "Spotify", "Podcasts"]
    theme_bg, theme_fg = ("#1E3A32", "#B8E3CF") if dark else ("#D3EADF", "#1E4A3C")
    cells = ""
    for n in names:
        if n == "Hekayetna":
            if themed:
                inner = mono.read_text().replace('fill="#FFFFFF"', f'fill="{theme_fg}"')
                inner = inner.replace('width="1024" height="1024"', 'width="150%" height="150%" style="position:absolute;left:-25%;top:-25%"')
                art = f'<div style="position:relative;width:100%;height:100%;background:{theme_bg}">{inner}</div>'
            else:
                art = (f'<div style="position:relative;width:100%;height:100%">'
                       f'<img src="{U(bg)}" style="position:absolute;inset:-25%;width:150%;height:150%">'
                       f'<img src="{U(fg)}" style="position:absolute;inset:-25%;width:150%;height:150%"></div>')
        else:
            art = standin(n, dark)
            if themed:
                art = f'<div style="width:100%;height:100%;filter:grayscale(1) {"brightness(.7)" if dark else "brightness(1.1)"} sepia(.5) hue-rotate(110deg)">{art}</div>'
        cells += f'<div class="app"><div class="ic">{art}</div><div class="lb">{"Hekayetna" if n == "Hekayetna" else n}</div></div>'
    return f"""<html><head><style>{FONTS}
    .phone{{width:412px;height:200px;background:{wall};padding:40px 20px 0}}
    .grid{{display:grid;grid-template-columns:repeat(5,1fr);row-gap:20px}}
    .app{{display:flex;flex-direction:column;align-items:center;gap:7px}}
    .ic{{width:56px;height:56px;border-radius:50%;overflow:hidden}}
    .lb{{font-size:12px;color:{'#E8E8E8' if dark else '#222'};white-space:nowrap}}
    </style></head><body><div class="phone"><div class="grid">{cells}</div></div></body></html>"""


def app_store() -> str:
    return f"""<html><head><style>{FONTS}
    .page{{width:390px;height:330px;background:#fff;padding:24px 20px}}
    .row{{display:flex;gap:16px}} .ic{{width:118px;height:118px;border-radius:26.5px;overflow:hidden;box-shadow:0 0 0 .5px rgba(0,0,0,.12)}}
    h1{{font-size:21px;font-weight:700;margin:4px 0 2px;color:#111}} .sub{{color:#6E6E73;font-size:14px;line-height:1.3}}
    .get{{margin-top:14px;display:inline-block;background:#3F6B5C;color:#fff;font-weight:700;font-size:15px;padding:6px 22px;border-radius:999px}}
    .stats{{display:flex;justify-content:space-between;border-top:1px solid #E5E5EA;margin-top:22px;padding-top:12px;color:#6E6E73;font-size:11px;text-align:center}}
    .stats b{{display:block;color:#3C3C43;font-size:17px;margin:3px 0}}
    .ar{{font-family:Cairo;font-weight:700}}
    </style></head><body><div class="page"><div class="row"><div class="ic"><img src="{U(ICON / 'store/app-store-icon-1024.png')}" width="118" height="118"></div>
    <div><h1>Hekayetna · <span class="ar">حكايتنا</span></h1><div class="sub">Family stories in their own voices</div><div class="get">Get</div></div></div>
    <div class="stats"><div>AGE<b>4+</b>Years</div><div>CATEGORY<b>Lifestyle</b>&nbsp;</div><div>LANGUAGES<b>AR</b>+ 1 more</div><div>SIZE<b>—</b>MB</div></div>
    <div style="margin-top:14px;display:flex;gap:10px;align-items:center"><img src="{U(ICON / 'store/app-store-icon-1024.png')}" width="40" style="border-radius:9px">
    <img src="{U(ICON / 'store/app-store-icon-1024.png')}" width="29" style="border-radius:6.5px"><span class="sub">search result · Settings sizes</span></div>
    </div></body></html>"""


def play_store() -> str:
    return f"""<html><head><style>{FONTS}
    .page{{width:412px;height:300px;background:#fff;padding:24px 22px}}
    .row{{display:flex;gap:18px;align-items:center}} .ic{{width:72px;height:72px;border-radius:21.6px;overflow:hidden;box-shadow:0 1px 3px rgba(0,0,0,.25)}}
    h1{{font-size:22px;font-weight:600;margin:0;color:#1F1F1F}} .dev{{color:#3F6B5C;font-weight:600;font-size:14px;margin-top:4px}} .sub{{color:#5F6368;font-size:12px}}
    .install{{margin-top:22px;background:#3F6B5C;color:#fff;font-weight:600;font-size:14px;padding:10px 0;border-radius:999px;text-align:center}}
    .stats{{display:flex;justify-content:space-around;margin-top:20px;color:#5F6368;font-size:12px;text-align:center}} .stats b{{display:block;color:#1F1F1F;font-size:14px}}
    .ar{{font-family:Cairo;font-weight:700}}
    </style></head><body><div class="page"><div class="row"><div class="ic"><img src="{U(ICON / 'store/play-icon-512.png')}" width="72" height="72"></div>
    <div><h1>Hekayetna · <span class="ar">حكايتنا</span></h1><div class="dev">Family stories</div><div class="sub">Contains no ads</div></div></div>
    <div class="stats"><div><b>New</b>reviews</div><div><b>E</b>Everyone</div><div><b>AR · EN</b>languages</div></div>
    <div class="install">Install</div></div></body></html>"""


def exploration() -> str:
    """The six first thumbnails (concept 1 drawn with the final letter)."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("concepts", ROOT / "tool/brand/concepts.py")
    c = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(c)
    cells = ""
    for i, (title, note, body) in enumerate(c.CONCEPTS(B), 1):
        p = BUILD / f"concept-{i}.svg"
        p.write_text(body)
        imgs = "".join(
            f'<img src="{U(p)}" width="{s}" style="border-radius:{s * 0.2237:.1f}px">' for s in (60, 40, 29)
        )
        pick = "outline:3px solid #9C4A21;outline-offset:5px;" if i == 1 else ""
        cells += (f'<div class="c"><div class="t">{i}. {title}</div><div class="r"><img src="{U(p)}" width="150" '
                  f'style="{pick}border-radius:33.5px"><div class="s l">{imgs}</div><div class="s d">{imgs}</div></div>'
                  f'<div class="n">{note}</div></div>')
    return f"""<html><head><style>{FONTS}
    body{{background:#FFFDF8}} .w{{width:1080px;padding:24px;display:grid;grid-template-columns:repeat(3,1fr);gap:28px 20px}}
    .t{{font-weight:600;font-size:15px;line-height:24px;height:24px;color:#25211D;margin-bottom:8px}} .r{{display:flex;gap:10px;align-items:center}}
    .s{{display:flex;flex-direction:column;gap:8px;align-items:center;padding:8px;border-radius:10px}} .l{{background:#F2F2F7}} .d{{background:#000}}
    .n{{font-size:12.5px;color:#5A645C;margin-top:8px;line-height:1.4}}
    </style></head><body><div class="w">{cells}</div></body></html>"""


def main() -> None:
    BUILD.mkdir(parents=True, exist_ok=True)
    pages = {
        "ios-home-light": (ios_home(False), 390, 520),
        "ios-home-dark": (ios_home(True), 390, 520),
        "android-home-light": (android_home(False), 412, 200),
        "android-home-dark": (android_home(True), 412, 200),
        "android-home-themed": (android_home(False, themed=True), 412, 200),
        "app-store-listing": (app_store(), 390, 330),
        "play-store-listing": (play_store(), 412, 300),
        "exploration": (exploration(), 1128, 640),
    }
    jobs = []
    for name, (html, w, h) in pages.items():
        f = BUILD / f"{name}.html"
        f.write_text(html)
        jobs.append({"html": str(f), "out": str(OUT / f"{name}.png"), "w": w, "h": h, "scale": 2})
    jf = BUILD / "jobs.json"
    jf.write_text(json.dumps(jobs))
    subprocess.run(["node", str(ROOT / "tool/brand/render.js"), str(jf)], check=True)
    print("ok:", len(jobs), "previews")


if __name__ == "__main__":
    main()
