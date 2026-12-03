"""The six exploration thumbnails (kept for the record; see docs/brand/app_icon.md).

Rough by design: one idea each, judged at 29/40/60 px on light and dark.
Concept 1 is drawn with the final mark from build_icons.py.
"""

import math


def CONCEPTS(B):  # noqa: N802
    TINT, SURF, SAND = "#E3ECE6", B.SURFACE, B.SAND
    TER, TER_D = B.TERRACOTTA, B.TERRACOTTA_DARK_MODE

    def wrap(inner):
        return B.svg(B.BG_RECT + inner, defs=B.GRAD)

    def leaf(x, y, ang, L, W, fill):
        return (f'<path transform="translate({x},{y}) rotate({ang})" d="M0,0 C{L * .3},{-W} {L * .75},{-W * .9} {L},0 '
                f'C{L * .75},{W * .9} {L * .3},{W} 0,0 Z" fill="{fill}"/>')

    def arc(cx, cy, r, a0, a1):
        p = lambda a: (cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a)))  # noqa: E731
        (x0, y0), (x1, y1) = p(a0), p(a1)
        return f"M{x0:.1f},{y0:.1f} A{r},{r} 0 0 1 {x1:.1f},{y1:.1f}"

    c2 = (f'<path d="M340,760 C430,620 520,470 690,300" fill="none" stroke="{TINT}" stroke-width="30" stroke-linecap="round"/>'
          + leaf(420, 640, -105, 250, 52, SURF) + leaf(470, 575, -20, 260, 52, TINT) + leaf(560, 460, -110, 240, 50, SURF)
          + leaf(610, 400, -15, 230, 48, TINT) + leaf(690, 300, -48, 180, 44, SURF)
          + f'<ellipse cx="455" cy="760" rx="70" ry="88" transform="rotate(-25 455 760)" fill="{TER_D}"/>')
    c3 = (f'<circle cx="512" cy="430" r="104" fill="{TER_D}"/>'
          f'<path d="M500,790 C350,780 238,670 236,500 C300,560 420,640 500,790 Z" fill="{SURF}"/>'
          f'<path d="M524,790 C674,780 786,670 788,500 C724,560 604,640 524,790 Z" fill="{TINT}"/>')
    c4 = "".join(
        f'<path d="M{512 - r},760 L{512 - r},560 A{r},{r} 0 0 1 {512 + r},560 L{512 + r},760" fill="none" '
        f'stroke="{c}" stroke-width="64" stroke-linecap="round"/>'
        for r, c in ((330, TINT), (225, SURF), (120, SAND))
    ) + f'<circle cx="512" cy="600" r="46" fill="{TER_D}"/>'
    c5 = (f'<path d="M300,800 L300,470 C300,330 395,232 512,232 C629,232 724,330 724,470 L724,800 L420,800 L330,880 L350,800 Z" '
          f'fill="{SAND}" stroke="{SAND}" stroke-width="20" stroke-linejoin="round"/>'
          f'<path d="M512,300 L512,790" stroke="{TINT}" stroke-width="14"/>'
          f'<path d="{arc(560, 560, 70, -50, 50)}" fill="none" stroke="{TER}" stroke-width="34" stroke-linecap="round"/>'
          f'<path d="{arc(560, 560, 140, -45, 45)}" fill="none" stroke="{TER}" stroke-width="34" stroke-linecap="round"/>')
    c6 = (f'<g transform="rotate(-32 512 560)"><path d="M512,330 C700,330 800,440 800,560 C800,690 700,790 512,790 '
          f'C460,790 414,782 376,766 L276,806 L304,716 C250,672 224,620 224,560 C224,440 324,330 512,330 Z" fill="{TER_D}"/></g>'
          + leaf(600, 330, -72, 200, 44, TINT))
    return [
        ("<bdi>ح بتحكي</bdi> · the letter speaks",
         "<bdi>ح</bdi>, first letter of <bdi>حكايتنا</bdi>, with two voice arcs leaving its open bowl. Reads as one bold letter + two marks at 29 px. Only concept that is ours alone.",
         B.icon_default()),
        ("Olive sprig + voice",
         "Roots bear fruit: a terracotta olive. Reads as a branch at 60 px but turns to twigs at 29 px; looks like any organic / eco app; the olive does not say voice.",
         wrap(c2)),
        ("A voice held safe",
         "Two olive-leaf hands cradle the voice. At small sizes it reads as a flower or a little person, which the brief rules out.",
         wrap(c3)),
        ("Generations, one voice",
         "Three nested arches, elder to child, around one voice. Reads as a rainbow or a fingerprint; the voice dot gets lost.",
         wrap(c4)),
        ("A bubble that is a door",
         "Speech bubble shaped like a home's arched door. Clear, but a bubble says chat app and sits too close to WhatsApp and Messages.",
         wrap(c5)),
        ("Wildcard · the olive bubble",
         "A speech bubble shaped like an olive with a leaf. At a glance it reads as a mango or a peach.",
         wrap(c6)),
    ]
