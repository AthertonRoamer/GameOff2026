"""Draws the items that need better than a flat icon, with the furniture's brushes and cel look:

    game/items/guns/pistol.png, pistol_suppressed.png, shotgun.png     the guns lying flat, seen from above (the inventory's icon, and on the floor)
    game/items/portable_generator/portable_generator.png               its icon in the inventory
    game/items/portable_generator/portable_generator_world.png         it on the floor, at the world's 176 px per metre (the fan and the lamp are drawn on top)

Run from the project folder:  python tools/art/make_items.py
Light comes from the top left. The icons are drawn at twice the size they are saved from, so their edges stay clean.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image, ImageDraw, ImageFilter  # noqa: E402
from make_furniture import silhouette  # noqa: E402
from make_props import S, shape, new, line, disc, dot, poly, hazard_band, bevel, composite, lin_grad, mask_of, finish, cel, GAME_PPM  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GUNS = ROOT / "game/items/guns"
GENERATOR = ROOT / "game/items/portable_generator"
ICON = 256  # the saved icons are this square

STEEL = ((150, 158, 172), (84, 92, 108))
STEEL_DARK = ((100, 108, 124), (50, 56, 70))
BLACK = ((68, 72, 84), (30, 32, 40))
GRIP = ((60, 60, 68), (28, 28, 34))
WOOD = ((172, 116, 70), (106, 66, 40))
BRASS = ((222, 184, 96), (150, 112, 50))
INK = (14, 16, 22)


def part(img, pts, colours, bev=3.0, ang=100.0):
    """A filled outline of any shape, lit from the top left, with a thin ink edge so one part reads against the next."""
    m = mask_of(img)
    ImageDraw.Draw(m).polygon([(x * S, y * S) for x, y in pts], fill=255)
    composite(img, m, lin_grad(img.size, colours[0], colours[1], ang))
    if bev:
        bevel(img, m, bev, 0.5, 0.5)
    line(img, list(pts) + [pts[0]], 2.0, INK, 190)
    return m


def screw(img, x, y, r=5):
    disc(img, x, y, r, (176, 182, 194), (70, 76, 92), bev=1.2)
    line(img, [(x - r * 0.6, y + r * 0.35), (x + r * 0.6, y - r * 0.35)], 1.4, INK, 220)


def trigger_guard(img, cx, cy, rx, ry):
    """The loop under a gun, and the trigger in it."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], outline=INK + (255,), width=int(11 * S))
    d.ellipse([(cx - rx + 2) * S, (cy - ry + 2) * S, (cx + rx - 2) * S, (cy + ry - 2) * S], outline=(96, 104, 120, 255), width=int(6 * S))
    img.alpha_composite(layer)
    part(img, [(cx - 2, cy - ry + 4), (cx + 9, cy - ry + 4), (cx + 3, cy + 4), (cx + 8, cy + ry - 8), (cx - 1, cy + ry - 10), (cx - 6, cy + 2)], STEEL, bev=1.5)


def pistol(suppressed=False):
    """Facing right. The suppressed one is the same frame with a darker slide and a can on the muzzle."""
    img = new(560, 300)
    slide = STEEL_DARK if suppressed else STEEL
    # the grip, raked back, with its panel and checkering
    part(img, [(92, 128), (196, 128), (176, 170), (150, 262), (140, 270), (66, 270), (60, 258), (84, 176), (74, 138)], BLACK)
    part(img, [(100, 158), (166, 158), (137, 250), (82, 250)], GRIP, bev=2.0)
    for k in range(9):
        line(img, [(98 - k * 2.0, 168 + k * 9), (158 - k * 2.8, 168 + k * 9)], 2.2, (104, 106, 118), 150)
    screw(img, 130, 172)
    screw(img, 106, 238)
    part(img, [(62, 262), (148, 262), (146, 280), (64, 280)], STEEL_DARK, bev=2.0)  # the magazine's base plate
    trigger_guard(img, 212, 160, 40, 31)
    # the frame under the slide
    part(img, [(70, 108), (372 if suppressed else 424, 108), (372 if suppressed else 420, 134), (330, 136), (318, 150), (180, 150), (166, 134), (78, 136), (62, 116)], BLACK)
    for k in range(3):  # the rail
        line(img, [(332 + k * 18, 139), (344 + k * 18, 139)], 4.0, (96, 104, 120), 210)
    # the slide
    end = 372 if suppressed else 428
    part(img, [(66, 56), (78, 46), (end - 10, 46), (end, 58), (end, 110), (66, 110)], slide, bev=4.0)
    line(img, [(76, 62), (end - 12, 62)], 3.0, (214, 220, 232), 130)  # the light along its top edge
    for k in range(6):  # the grooves the slide is pulled by
        line(img, [(94 + k * 12, 68), (86 + k * 12, 104)], 4.5, INK, 205)
        line(img, [(99 + k * 12, 68), (91 + k * 12, 104)], 1.6, (190, 196, 210), 150)
    shape(img, "rect", (206, 62, 262, 84), (34, 36, 44), (58, 62, 74), r=4, bev=1.5, hi=0.2)  # the ejection port
    shape(img, "rect", (212, 68, 250, 80), BRASS[0], BRASS[1], r=5, bev=1.2)  # the round in it
    part(img, [(74, 46), (78, 30), (102, 30), (108, 46)], BLACK, bev=1.5)  # rear sight
    part(img, [(end - 42, 46), (end - 34, 32), (end - 22, 32), (end - 18, 46)], BLACK, bev=1.5)  # front sight
    part(img, [(52, 66), (66, 58), (66, 92), (50, 88)], STEEL_DARK, bev=1.5)  # hammer
    shape(img, "rect", (178, 110, 232, 122), STEEL[0], STEEL[1], r=5, bev=1.5)  # the slide stop
    screw(img, 168, 118, 6)
    if suppressed:
        shape(img, "rect", (370, 60, 390, 106), STEEL[0], STEEL[1], r=3, bev=2)  # the thread collar
        shape(img, "rect", (388, 48, 536, 118), (92, 98, 112), (36, 40, 52), ang=90, r=14, bev=5)  # the can
        line(img, [(398, 60), (524, 60)], 4.0, (180, 188, 204), 140)
        for x in (410, 424, 506, 520):
            line(img, [(x, 52), (x, 114)], 3.0, INK, 190)
        shape(img, "ellipse", (526, 70, 540, 96), (24, 26, 32), (12, 14, 18), bev=0)
    else:
        shape(img, "rect", (426, 62, 446, 92), STEEL_DARK[0], STEEL_DARK[1], r=4, bev=2)  # the muzzle
        shape(img, "ellipse", (439, 68, 450, 86), (20, 22, 28), (10, 12, 16), bev=0)
        dot(img, end - 12, 76, 4, (206, 96, 70), 230)
    return img


def shotgun():
    """A side by side double barrel, break action, facing right."""
    img = new(900, 300)
    # the stock: a long wooden butt with a pistol wrist, and a rubber pad
    part(img, [(36, 122), (150, 104), (250, 96), (318, 96), (318, 150), (270, 156), (230, 188), (196, 190), (180, 170), (60, 232), (40, 226)], WOOD, bev=5.0)
    part(img, [(18, 124), (38, 120), (46, 230), (26, 232)], GRIP, bev=2.5)
    for k, (y0, y1) in enumerate(((132, 196), (152, 176), (122, 150))):  # the grain
        line(img, [(62, y0 + 6), (126, y0 - 4 + k * 3), (196, y1 - 56), (262, y1 - 62)], 2.4, (92, 56, 34), 150)
    for k in range(5):  # checkering at the wrist
        line(img, [(206 + k * 12, 126), (190 + k * 12, 172)], 2.0, (70, 42, 26), 190)
        line(img, [(196 + k * 12, 126), (222 + k * 12, 172)], 2.0, (70, 42, 26), 150)
    screw(img, 66, 140, 6)
    # the receiver
    part(img, [(308, 86), (420, 86), (432, 98), (432, 148), (398, 160), (308, 156)], STEEL, bev=4.0)
    line(img, [(318, 98), (416, 98)], 3.0, (220, 226, 238), 130)
    shape(img, "ellipse", (340, 108, 396, 142), STEEL_DARK[0], STEEL_DARK[1], bev=2)  # the engraved side plate
    line(img, [(350, 126), (364, 116), (374, 134), (388, 122)], 2.2, BRASS[0], 210)
    screw(img, 322, 138, 5)
    screw(img, 416, 112, 5)
    part(img, [(322, 86), (332, 68), (352, 68), (346, 86)], BLACK, bev=1.5)  # the hammer / break lever
    trigger_guard(img, 358, 180, 46, 28)
    part(img, [(386, 162), (396, 162), (392, 182), (384, 190), (382, 174)], STEEL, bev=1.2)  # the second trigger
    # the two barrels, one above the other, and the rib along them
    for top, bottom, colours in ((86, 112, STEEL), (112, 138, STEEL_DARK)):
        shape(img, "rect", (428, top, 870, bottom), colours[0], colours[1], ang=90, r=5, bev=3.5)
        line(img, [(438, top + 7), (858, top + 7)], 3.0, (216, 224, 238), 130)
    shape(img, "rect", (428, 78, 868, 88), STEEL_DARK[0], STEEL_DARK[1], ang=90, r=3, bev=1.5)
    dot(img, 856, 74, 6, BRASS[0])
    for y in (99, 125):
        shape(img, "ellipse", (858, y - 11, 880, y + 11), (30, 32, 40), (12, 14, 18), bev=0)
    shape(img, "rect", (800, 82, 814, 142), BLACK[0], BLACK[1], r=3, bev=2)  # the barrel band
    # the wooden fore end under the barrels
    part(img, [(432, 138), (668, 138), (656, 166), (614, 176), (466, 176), (432, 156)], WOOD, bev=4.5)
    for k in range(9):
        line(img, [(480 + k * 17, 145), (470 + k * 17, 170)], 2.2, (70, 42, 26), 180)
    line(img, [(446, 148), (560, 152), (652, 146)], 2.0, (214, 160, 104), 150)
    shape(img, "rect", (668, 138, 692, 150), STEEL[0], STEEL[1], r=3, bev=1.5)
    return img


def icon_of(img, tilt=28.0):
    """A gun tilted to fill a square, with the ink outline and soft shadow the rest of the art has."""
    img = img.rotate(tilt, resample=Image.BICUBIC, expand=True)
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    box = img.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox()
    img = img.crop(box)
    inner = ICON - 20
    k = inner / max(img.size)
    img = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    body = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    body.alpha_composite(img, ((ICON - img.width) // 2, (ICON - img.height) // 2))
    return outlined(body)


def outlined(body, ink=3):
    """A dark ink line round a sprite and a soft shadow under it."""
    alpha = body.split()[3]
    ring = alpha.filter(ImageFilter.MaxFilter(ink * 2 + 1))
    out = Image.new("RGBA", body.size, (0, 0, 0, 0))
    shadow = Image.new("RGBA", body.size, (4, 6, 14, 0))
    shadow.putalpha(Image.eval(ring, lambda v: int(v * 0.5)).filter(ImageFilter.GaussianBlur(4)))
    out.alpha_composite(shadow, (3, 5))
    edge = Image.new("RGBA", body.size, INK + (0,))
    edge.putalpha(ring)
    out.alpha_composite(edge)
    out.alpha_composite(body)
    return out


# ------------------------------------------------------------------ the portable generator, from above: an open frame round an engine and its tank
W, H, PAD = 168, 128, 20
# where PortableGeneratorVisual draws its fan and lamp, in body pixels (keep in step with portable_generator_visual.gd)
FAN = (46, 76)
LAMP = (139, 66)


def portable():
    img = new(W + PAD * 2, H + PAD * 2)
    o = PAD

    def at(x, y):
        return o + x, o + y

    def box(x0, y0, x1, y1):
        return (o + x0, o + y0, o + x1, o + y1)

    shape(img, "rect", box(10, 16, W - 10, H - 8), (54, 60, 74), (28, 32, 42), r=10, bev=3)  # the drip tray
    for x in (22, W - 46):  # rubber feet
        shape(img, "rect", box(x, H - 12, x + 24, H), (46, 48, 56), (22, 24, 30), r=4, bev=2)
    # the engine on the left, under its fan guard
    shape(img, "rect", box(16, 44, 78, 110), (146, 154, 168), (76, 84, 100), r=8, bev=3)
    for k in range(5):  # cooling fins
        line(img, [at(18, 48 + k * 4), at(76, 48 + k * 4)], 1.6, (44, 50, 62), 210)
    fx, fy = at(*FAN)
    disc(img, fx, fy, 25, (166, 174, 188), (68, 76, 92), bev=2.5)
    disc(img, fx, fy, 20, (30, 33, 42), (16, 18, 24), bev=0)
    for k in range(5):
        a = math.radians(k * 72 + 20)
        poly(img, [(fx, fy), (fx + math.cos(a - 0.4) * 18, fy + math.sin(a - 0.4) * 18), (fx + math.cos(a + 0.4) * 18, fy + math.sin(a + 0.4) * 18)], fill=(96, 104, 120, 255), outline=(20, 22, 28, 255), width=1.0)
    disc(img, fx, fy, 6, (180, 186, 198), (86, 94, 108), bev=1.2)
    # the fuel tank along the top: the same worn plant yellow as the facility's generators
    shape(img, "rect", box(16, 12, 112, 42), (188, 152, 70), (122, 94, 44), ang=100, r=13, bev=4)
    line(img, [at(28, 19), at(100, 19)], 2.4, (236, 208, 136), 150)
    disc(img, *at(40, 27), 9, (96, 102, 116), (40, 44, 56), bev=2)  # the filler cap
    disc(img, *at(40, 27), 4, (170, 82, 66), (108, 46, 38), bev=1)
    hazard_band(img, box(62, 29, 104, 37), (196, 164, 60), (34, 32, 30), 8)
    # the alternator and control box on the right
    shape(img, "rect", box(84, 48, W - 16, 112), (168, 138, 72), (110, 86, 44), r=7, bev=3.5)
    shape(img, "rect", box(92, 55, W - 22, 104), (72, 80, 96), (40, 46, 60), r=4, bev=2.2)
    disc(img, *at(*LAMP), 7, (150, 156, 168), (70, 76, 90), bev=1.2)
    disc(img, *at(*LAMP), 4.5, (28, 32, 40), (18, 20, 26), bev=0)
    disc(img, *at(107, 66), 9, (222, 220, 208), (176, 174, 164), bev=1.5)  # the dial
    line(img, [at(107, 66), at(112, 61)], 1.6, (170, 60, 50), 255)
    for x in (103, 125):  # two sockets
        shape(img, "rect", box(x, 84, x + 16, 98), (34, 38, 48), (20, 22, 30), r=3, bev=1.2)
        dot(img, o + x + 5, o + 91, 2, (150, 158, 172))
        dot(img, o + x + 11, o + 91, 2, (150, 158, 172))
    shape(img, "rect", box(136, 51, 147, 56), (170, 82, 66), (108, 46, 38), r=2, bev=1)  # the switch
    # the exhaust and the cables
    shape(img, "rect", box(114, 16, W - 24, 36), (150, 156, 168), (70, 76, 90), ang=90, r=8, bev=2.5)
    disc(img, *at(W - 24, 26), 7, (150, 156, 168), (60, 66, 80), bev=1.5)
    dot(img, o + W - 24, o + 26, 3.5, (14, 16, 20))
    for pts, colour in (([at(78, 56), at(86, 50), at(98, 55)], (26, 28, 34)), ([at(76, 100), at(86, 108), at(96, 102)], (150, 60, 48))):
        line(img, pts, 3.4, colour, 255)
    # the tube frame round it all, with the handle it is carried by
    rail = ((176, 184, 198), (92, 100, 116))
    for b in (box(4, 6, W - 4, 13), box(4, H - 16, W - 4, H - 9), box(4, 6, 12, H - 9), box(W - 12, 6, W - 4, H - 9)):
        shape(img, "rect", b, rail[0], rail[1], r=3.5, bev=1.8)
    shape(img, "rect", box(58, 0, 110, 8), (46, 48, 58), (24, 26, 32), r=3.5, bev=1.6)
    for x, y in ((8, 10), (W - 8, 10), (8, H - 12), (W - 8, H - 12)):
        disc(img, *at(x, y), 4, (196, 202, 214), (100, 108, 122), bev=1)
    for x, y, r in ((28, 104, 2.0), (150, 106, 1.6), (74, 22, 1.6)):
        dot(img, o + x, o + y, r, (104, 70, 46), 170)  # rust

    done = finish(img)
    return done.resize((round(done.width / GAME_PPM), round(done.height / GAME_PPM)), Image.LANCZOS)  # cel() shrinks by GAME_PPM: this keeps the body 168 x 128


def main():
    for name, art, tilt in (("pistol", pistol(), 30.0), ("pistol_suppressed", pistol(True), 30.0), ("shotgun", shotgun(), 38.0)):
        icon_of(art, tilt).save(GUNS / f"{name}.png")
        print(name)
    sprite, size = silhouette(cel(portable()))
    sprite.save(GENERATOR / "portable_generator_world.png")
    print("portable generator", sprite.size, "body", size)
    big = sprite.resize((sprite.width * 2, sprite.height * 2), Image.LANCZOS)
    box = big.split()[3].point(lambda v: 255 if v >= 250 else 0).getbbox()
    big = big.crop(box)
    k = (ICON - 16) / max(big.size)
    big = big.resize((round(big.width * k), round(big.height * k)), Image.LANCZOS)
    icon = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    icon.alpha_composite(big, ((ICON - big.width) // 2, (ICON - big.height) // 2))
    outlined(icon, 2).save(GENERATOR / "portable_generator.png")


if __name__ == "__main__":
    main()
