#!/usr/bin/env python3
"""Draw each edition's wallpaper from its palette.

Usage: scripts/wallpapers.py [rice ...]   (needs rsvg-convert and ImageMagick)

The art is original and generated, so it can be redistributed with the ISOs.
"""
import math, pathlib, random, re, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
W, H = 3840, 2160


def palette(rice):
    text = (ROOT / "rices" / rice / "theme.conf").read_text()
    return {k: "#" + v for k, v in re.findall(r"^(\w+)=([0-9a-f]{6})\b", text, re.M)}


def mix(a, b, t):
    a, b = (([int(c[i:i + 2], 16) for i in (1, 3, 5)]) for c in (a, b))
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(a, b))


def gradient(id, stops, x2=0, y2=1, extra=""):
    body = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<linearGradient id="{id}" x1="0" y1="0" x2="{x2}" y2="{y2}" {extra}>{body}</linearGradient>'


def radial(id, stops):
    body = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<radialGradient id="{id}">{body}</radialGradient>'


def ridge(rng, base, amp, step=12, rough=5):
    """A smooth, irregular hill line made of a few sine waves."""
    waves = [(rng.uniform(0.6, 1.4) * (i + 1), rng.uniform(0, 6.28), 1 / (i + 1) ** 1.15) for i in range(rough)]
    total = sum(w[2] for w in waves)
    return [(x, base + amp * sum(a * math.sin(f * 6.28 * x / W + p) for f, p, a in waves) / total)
            for x in range(0, W + step, step)]


def fill(points, colour, extra=""):
    path = "M0,%d " % H + " ".join(f"L{x},{y:.1f}" for x, y in points) + f" L{W},{H} Z"
    return f'<path d="{path}" fill="{colour}" {extra}/>'


def stars(rng, n, ymax, colour, rmax=3.2):
    out = []
    for _ in range(n):
        y = ymax * rng.random() ** 1.4
        out.append(f'<circle cx="{rng.uniform(0, W):.0f}" cy="{y:.0f}" r="{rng.uniform(0.8, rmax):.1f}" '
                   f'fill="{colour}" opacity="{rng.uniform(0.2, 0.9) * (1 - y / ymax * 0.7):.2f}"/>')
    return "".join(out)


def catppuccin(p, rng):
    """Layered lavender hills at dusk."""
    sky = gradient("sky", [(0, p["MANTLE"], 1), (.45, mix(p["BASE"], p["ACCENT"], .22), 1), (.8, mix(p["ACCENT"], p["MAGENTA"], .5), 1)])
    glow = radial("glow", [(0, "#fff3e6", .95), (.16, p["YELLOW"], .55), (.45, p["MAGENTA"], .22), (1, p["ACCENT"], 0)])
    body = f'<rect width="{W}" height="{H}" fill="url(#sky)"/>' + stars(rng, 260, 1000, p["TEXT"])
    body += f'<circle cx="2560" cy="1110" r="980" fill="url(#glow)"/><circle cx="2560" cy="1110" r="150" fill="#fff0e4"/>'
    layers = 7
    for i in range(layers):
        t = i / (layers - 1)
        colour = mix(mix(p["ACCENT"], p["MAGENTA"], .35), p["MANTLE"], .22 + .78 * t ** .7)
        body += fill(ridge(rng, 1180 + 135 * i, 130 - 9 * i, rough=6), colour)
        body += fill([(x, y + 90) for x, y in ridge(rng, 1220 + 135 * i, 60)], p["BLUE"], 'opacity="0.035"')
    return sky + glow, body


def tokyonight(p, rng):
    """A night skyline over water, lit by a striped neon sun."""
    horizon = 1480
    defs = gradient("sky", [(0, "#0b0c14", 1), (.55, p["BASE"], 1), (1, mix(p["BASE"], p["MAGENTA"], .5), 1)])
    defs += gradient("sun", [(0, p["YELLOW"], 1), (.45, p["RED"], 1), (1, p["MAGENTA"], 1)])
    defs += radial("halo", [(0, p["RED"], .5), (.5, p["MAGENTA"], .2), (1, p["MAGENTA"], 0)])
    defs += gradient("water", [(0, mix(p["BASE"], p["MAGENTA"], .4), 1), (.5, p["MANTLE"], 1), (1, "#0b0c14", 1)])
    cx, r = 1920, 560
    cuts = "".join(f'<rect x="0" y="{horizon - 470 + i * 78}" width="{W}" height="{8 + i * 7}" fill="black"/>' for i in range(6))
    defs += f'<mask id="cut"><rect width="{W}" height="{H}" fill="white"/>{cuts}</mask>'
    sun_y = horizon - 330
    body = f'<rect width="{W}" height="{horizon}" fill="url(#sky)"/>' + stars(rng, 420, 1200, p["TEXT"], 2.8)
    body += f'<circle cx="{cx}" cy="{sun_y}" r="1250" fill="url(#halo)"/><circle cx="{cx}" cy="{sun_y}" r="{r}" fill="url(#sun)" mask="url(#cut)"/>'
    neon = [p[c] for c in ("CYAN", "BLUE", "MAGENTA", "RED", "YELLOW")]
    for depth, (shade, low, high, lit) in enumerate([(.30, 120, 420, .10), (.10, 90, 560, .20), (0, 60, 330, .30)]):
        colour = mix(mix("#0d0e17", p["BASE"], .5), p["MAGENTA"], shade)
        x = -40
        while x < W:
            w = rng.randint(70, 210)
            edge = min(1, abs(x + w / 2 - cx) / 1500)            # keep the middle low, so the sun shows
            h = rng.uniform(low, high) * (.35 + .95 * edge)
            y = horizon - h
            body += f'<rect x="{x}" y="{y:.0f}" width="{w}" height="{h + 2:.0f}" fill="{colour}"/>'
            if rng.random() < .22:
                body += f'<rect x="{x + w // 2 - 3}" y="{y - 90:.0f}" width="6" height="92" fill="{colour}"/><circle cx="{x + w // 2}" cy="{y - 92:.0f}" r="7" fill="{p["RED"]}"/>'
            if depth and rng.random() < .3:
                body += f'<rect x="{x}" y="{y:.0f}" width="{w}" height="5" fill="{rng.choice(neon)}" opacity="0.9"/>'
            for wy in range(int(y) + 24, horizon - 20, 32):
                for wx in range(x + 14, x + w - 18, 26):
                    if rng.random() < lit:
                        body += f'<rect x="{wx}" y="{wy}" width="11" height="15" fill="{rng.choice(neon)}" opacity="{rng.uniform(.35, .95):.2f}"/>'
            x += w + rng.choice((0, 0, 6, 18))
    body += f'<rect y="{horizon}" width="{W}" height="{H - horizon}" fill="url(#water)"/>'
    for _ in range(520):
        t = rng.random() ** 1.6
        y = horizon + 6 + t * (H - horizon)
        spread = 420 + 900 * t
        x = rng.gauss(cx, spread * .6)
        w = rng.uniform(40, 260) * (.4 + t)
        near = abs(x - cx) < 520
        body += f'<rect x="{x - w / 2:.0f}" y="{y:.0f}" width="{w:.0f}" height="{2 + 5 * t:.1f}" rx="3" fill="{rng.choice([p["RED"], p["YELLOW"], p["MAGENTA"]] if near else neon)}" opacity="{rng.uniform(.12, .55) * (1 - t * .6):.2f}"/>'
    body += f'<rect y="{horizon - 2}" width="{W}" height="4" fill="{p["CYAN"]}" opacity="0.7"/>'
    return defs, body


def gruvbox(p, rng):
    """Flat 70s sunburst: rainbow bands sweeping out of a square-cut horizon."""
    bands = [p["RED"], p["ACCENT"], p["YELLOW"], p["GREEN"], p["CYAN"], p["BLUE"]]
    body = f'<rect width="{W}" height="{H}" fill="{p["BASE"]}"/>'
    cx, cy = 2700, 1560
    for i in range(24):
        a, b = math.radians(i * 15), math.radians(i * 15 + 7.5)
        body += f'<path d="M{cx},{cy} L{cx + 4500 * math.cos(a):.0f},{cy + 4500 * math.sin(a):.0f} L{cx + 4500 * math.cos(b):.0f},{cy + 4500 * math.sin(b):.0f} Z" fill="{p["SURFACE"]}" opacity="0.45"/>'
    bw = 92
    for i, colour in enumerate(bands):
        r = 1060 - i * bw
        body += f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{colour}"/>'
    body += f'<circle cx="{cx}" cy="{cy}" r="{1060 - len(bands) * bw}" fill="{p["TEXT"]}"/>'
    # Ground, with the bands running off to the left
    body += f'<rect y="{cy}" width="{W}" height="{H - cy}" fill="{p["MANTLE"]}"/>'
    for i, colour in enumerate(bands):
        body += f'<rect y="{cy + i * 40}" width="{W}" height="{40 - i * 5}" fill="{colour}"/>'
    # Mountains cut from flat shapes
    for pts, colour in [([(300, cy), (1000, 820), (1600, cy)], p["OVERLAY"]), ([(1000, 820), (1130, 1185), (1010, 1300), (1190, cy), (1600, cy)], p["SURFACE"]),
                        ([(1000, 820), (1112, 958), (1040, 1010), (985, 950), (905, 1015), (880, 948)], p["TEXT"]),
                        ([(-200, cy), (380, 1080), (960, cy)], p["SURFACE"]), ([(380, 1080), (440, 1300), (380, 1400), (520, cy), (960, cy)], p["MANTLE"])]:
        body += f'<polygon points="{" ".join(f"{x},{y}" for x, y in pts)}" fill="{colour}"/>'
    return "", body


def rosepine(p, rng):
    """Misty pines under a pale rose moon."""
    defs = gradient("sky", [(0, "#12101c", 1), (.5, mix(p["BASE"], p["ACCENT2"], .22), 1), (1, mix(p["ACCENT"], p["BASE"], .35), 1)])
    defs += radial("halo", [(0, p["ACCENT"], .55), (.3, p["ACCENT"], .2), (1, p["ACCENT"], 0)])
    defs += gradient("mist", [(0, p["ACCENT"], 0), (1, mix(p["ACCENT"], p["ACCENT2"], .5), .20)])
    body = f'<rect width="{W}" height="{H}" fill="url(#sky)"/>' + stars(rng, 300, 1100, p["TEXT"], 2.6)
    body += f'<circle cx="1180" cy="700" r="900" fill="url(#halo)"/><circle cx="1180" cy="700" r="235" fill="{mix(p["ACCENT"], "#ffffff", .45)}"/>'
    for x, y, r in ((1110, 640, 46), (1250, 760, 62), (1215, 610, 26), (1090, 800, 34)):
        body += f'<circle cx="{x}" cy="{y}" r="{r}" fill="{p["ACCENT"]}" opacity="0.35"/>'
    layers = 5
    for i in range(layers):
        t = i / (layers - 1)
        colour = mix(mix(p["ACCENT2"], p["ACCENT"], .4), "#110f1a", .42 + .56 * t)
        line = ridge(rng, 1180 + 185 * i, 120, rough=4)
        trees = ""
        x = -60
        size = 90 + 330 * t ** 1.5
        while x < W + 60:
            ground = line[max(0, min(len(line) - 1, int(x / 12)))][1] + 30
            h = size * rng.uniform(.65, 1.35)
            w = h * rng.uniform(.30, .40)
            pts, tiers = [], 9
            for s in range(tiers + 1):                         # left side, going down
                k = s / tiers
                pts.append((x - w / 2 * k * rng.uniform(.85, 1.1), ground - h * (1 - k)))
                if s < tiers:
                    pts.append((x - w / 2 * k * .55, ground - h * (1 - k) - h * .008))
            right = [(2 * x - px + rng.uniform(-.03, .03) * w, py) for px, py in reversed(pts)]
            trees += f'<polygon points="{" ".join(f"{a:.0f},{b:.0f}" for a, b in pts + right)}"/>'
            x += w * rng.uniform(.35, 1.0)
        body += f'<g fill="{colour}">{trees}</g>' + fill(line, colour)
        if i < layers - 1:
            body += f'<rect y="{1080 + 185 * i:.0f}" width="{W}" height="420" fill="url(#mist)"/>' + fill([(x, y + 420) for x, y in line], colour, 'opacity="0.0"')
    return defs, body


def main():
    names = sys.argv[1:] or [d.name for d in sorted((ROOT / "rices").iterdir())]
    for name in names:
        defs, body = globals()[name](palette(name), random.Random(name))
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}"><defs>{defs}</defs>{body}</svg>'
        with tempfile.TemporaryDirectory() as tmp:
            src, png = pathlib.Path(tmp, "w.svg"), pathlib.Path(tmp, "w.png")
            src.write_text(svg)
            subprocess.run(["rsvg-convert", "--unlimited", "-o", png, src], check=True)
            # A little grain hides banding in the gradients
            grain = [] if name == "gruvbox" else ["-attenuate", "0.05", "+noise", "Gaussian"]
            subprocess.run(["magick", png, *grain, "-quality", "88", ROOT / "rices" / name / "wallpaper.jpg"], check=True)
        print(f"rices/{name}/wallpaper.jpg")


if __name__ == "__main__":
    main()
