import json, math, sys
from PIL import Image, ImageDraw, ImageFilter

"""Renders the app icon PNGs (spec §11 M8).
Usage: python3 Tools/render_app_icon.py PeriodicHelix/Resources/elements.json PeriodicHelix/Resources/Assets.xcassets/AppIcon.appiconset
Needs Pillow."""
elements_path, out_dir = sys.argv[1], sys.argv[2]
els = json.load(open(elements_path))
els = els if isinstance(els, list) else els["elements"]
colors = {"alkaliMetal": 0xFF7A59, "alkalineEarthMetal": 0xFFC145, "transitionMetal": 0x7FB7FF,
          "postTransitionMetal": 0x8FD6C1, "metalloid": 0xC9E27A, "reactiveNonmetal": 0x7EE8A8,
          "nobleGas": 0x6FDCF0, "lanthanide": 0xC3A3FF, "actinide": 0xF6A0C8, "unknown": 0xB9C0CC}
def rgb(h): return ((h >> 16) & 255, (h >> 8) & 255, h & 255)
cat_key = next(k for k in els[0] if "categ" in k.lower())

S = 2048                      # supersampled
def render(size_frac):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # background: deep navy radial gradient
    bg = Image.new("RGBA", (S, S))
    px = bg.load()
    for y in range(S):
        for x in range(0, S):
            d = math.hypot(x - S * 0.5, y - S * 0.42) / (S * 0.75)
            t = min(d, 1)
            a, b = (34, 44, 88), (8, 11, 26)
            px[x, y] = tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)
    img.alpha_composite(bg)

    N, per_turn = 32, 12
    cx, R, turn_h = S * 0.5, S * 0.30, S * 0.215
    base = S * 0.5 + turn_h * (N - 1) / per_turn / 2
    tiles = []
    for i in range(N):
        th = 2 * math.pi * i / per_turn + 0.35
        depth = math.cos(th)                      # +1 toward the viewer
        x = cx + R * math.sin(th)
        y = base - turn_h * (i / per_turn) + R * 0.38 * depth
        scale = 1 + 0.32 * depth
        tiles.append((i, th, depth, x, y, scale))

    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    tw = S * 0.105
    items = []
    for i, th, depth, x, y, sc in tiles:
        items.append((depth, "tile", i))
        if i + 1 < N:
            items.append(((depth + tiles[i + 1][2]) / 2 - 0.001, "seg", i))
    items.sort()
    pink = (255, 92, 138)
    for depth, kind, i in items:
        shade = 0.45 + 0.55 * (depth + 1) / 2     # back of the helix is dimmer
        if kind == "seg":
            a, b = tiles[i], tiles[i + 1]
            w = int(S * 0.014 * (1 + 0.32 * depth))
            col = tuple(int(c * shade) for c in pink) + (255,)
            d.line([(a[3], a[4]), (b[3], b[4])], fill=col, width=w)
            d.ellipse([a[3] - w / 2, a[4] - w / 2, a[3] + w / 2, a[4] + w / 2], fill=col)
        else:
            _, th, dep, x, y, sc = tiles[i]
            base_col = rgb(colors.get(els[i][cat_key], 0xB9C0CC))
            col = tuple(int(c * shade) for c in base_col) + (255,)
            w = tw * sc * max(0.28, abs(math.cos(th)))  # facing outward: narrower at the sides
            h = tw * sc
            r = min(w, h) * 0.22
            d.rounded_rectangle([x - w / 2, y - h / 2, x + w / 2, y + h / 2], radius=r, fill=col)
    # soft glow under the path and tiles
    glow = layer.filter(ImageFilter.GaussianBlur(S * 0.012))
    img.alpha_composite(glow)
    img.alpha_composite(layer)
    return img

full = render(1)
full.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f"{out_dir}/ios-1024.png")

# macOS: rounded square inset on a transparent canvas, with a soft shadow (Big Sur grid: 824 of 1024)
mac = Image.new("RGBA", (S, S), (0, 0, 0, 0))
inset, size = int(S * 100 / 1024), int(S * 824 / 1024)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle([inset, inset, inset + size, inset + size], radius=int(size * 0.225), fill=255)
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(S * 0.012)).point(lambda v: int(v * 0.45)))
mac.alpha_composite(shadow, (0, int(S * 0.012)))
scaled = full.resize((size, size), Image.LANCZOS)
content = Image.new("RGBA", (S, S), (0, 0, 0, 0))
content.paste(scaled, (inset, inset))
content.putalpha(mask)
mac.alpha_composite(content)
mac1024 = mac.resize((1024, 1024), Image.LANCZOS)
for pt in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        mac1024.resize((pt * scale, pt * scale), Image.LANCZOS).save(f"{out_dir}/mac-{pt}@{scale}x.png")
print("done")
