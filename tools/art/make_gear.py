"""Draws the rest of the items and gadgets to the same bar as the guns and the generators (make_items.py, make_generator.py):

    game/items/<item>/<item>.png                 the gear's inventory pictures (also how it lies on the floor)
    game/items/artifacts/icons/<relic>.png       the six relics
    game/items/coms_hacker/coms_hacker_world.png the coms hacker set down (its light is drawn on top)
    game/items/tripwire/tripwire_peg.png         the peg at each end of a tripwire
    game/turrets/art/turret_base.png             the turret's mount
    game/turrets/art/turret_head.png, _broken    its gun, facing right, turning about the middle of the picture
    game/gadgets/art/smoke_puff.png              one billow of smoke

Run from the project folder:  python tools/art/make_gear.py            (add a folder name to also save a preview sheet there)
Light comes from the top left. World pictures are at 176 px per metre (shown at 0.25).
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFilter  # noqa: E402
from make_furniture import silhouette  # noqa: E402
from make_items import part, screw, outlined, INK, ICON, STEEL, STEEL_DARK, BLACK, GRIP, WOOD, BRASS  # noqa: E402
from make_props import S, shape, new, line, disc, dot, poly, hazard_band, bevel, composite, lin_grad, rad_grad, mask_of, finish, cel, noise, GAME_PPM  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
ITEMS = ROOT / "game/items"
SIZE = 512  # the icons are drawn on a square this big, then brought down

OLIVE = ((124, 136, 92), (64, 74, 46))
YELLOW = ((196, 160, 76), (120, 92, 42))
CASE = ((214, 214, 204), (132, 136, 136))
RED = ((196, 76, 68), (112, 36, 36))
GOLD = ((240, 204, 108), (142, 102, 36))
BRONZE = ((196, 136, 84), (96, 58, 34))
JADE = ((126, 214, 164), (30, 104, 76))
OBSIDIAN = ((86, 78, 108), (20, 18, 30))
STONE = ((128, 112, 90), (66, 56, 44))
RUBY = ((255, 112, 126), (122, 16, 40))
LENS = ((140, 240, 170), (16, 90, 52))


def fit(img, tilt=0.0):
    """The drawing, turned, trimmed to what is in it, filled into the icon square, inked and given its shadow."""
    if tilt:
        img = img.rotate(tilt, resample=Image.BICUBIC, expand=True)
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    img = img.crop(img.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox())
    k = (ICON - 20) / max(img.size)
    img = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    body = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    body.alpha_composite(img, ((ICON - img.width) // 2, (ICON - img.height) // 2))
    return outlined(body)


def gem(img, cx, cy, rx, ry, colours=RUBY, setting=GOLD):
    """A cut stone in a collar, in flat tones: the stone, its lit upper face and one glint."""
    shape(img, "ellipse", (cx - rx - 8, cy - ry - 8, cx + rx + 8, cy + ry + 8), setting[0], setting[1], bev=3)
    pts = [(cx + math.cos(k * math.pi / 3) * rx, cy + math.sin(k * math.pi / 3) * ry) for k in range(6)]
    part(img, pts, (colours[1], colours[1]), bev=0)
    poly(img, [pts[3], pts[4], pts[5], pts[0], (cx + rx * 0.4, cy + ry * 0.1), (cx - rx * 0.4, cy + ry * 0.1)], fill=colours[0] + (255,))
    dot(img, cx - rx * 0.3, cy - ry * 0.38, max(4.0, rx * 0.18), (255, 255, 255), 240)

def speckle(img, mask, colour, count, radius, alpha, seed):
    """Age on a surface: soft flecks, kept inside a part."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    box = mask.getbbox()
    rng = random.Random(seed)
    for _ in range(count):
        x, y = rng.uniform(box[0], box[2]), rng.uniform(box[1], box[3])
        r = rng.uniform(0.4, 1.0) * radius * S
        d.ellipse([x - r, y - r, x + r, y + r], fill=colour + (int(rng.uniform(0.4, 1.0) * alpha),))
    layer = layer.filter(ImageFilter.GaussianBlur(S * 0.8))
    layer.putalpha(Image.fromarray(np.minimum(np.asarray(layer.split()[3]), np.asarray(mask))))
    img.alpha_composite(layer)


# ------------------------------------------------------------------ the gear
def ammo_box():
    img = new(SIZE, SIZE)
    # the lid, open and leaning back
    part(img, [(86, 74), (426, 74), (446, 190), (66, 190)], OLIVE, bev=6, ang=95)
    shape(img, "rect", (112, 98, 400, 168), (96, 106, 70), (58, 66, 42), r=8, bev=3)
    hazard_band(img, (132, 112, 222, 128), (196, 164, 60), (34, 32, 30), 18)
    for x in (122, 390):
        screw(img, x, 156, 7)
    # the tin
    part(img, [(60, 198), (452, 198), (440, 420), (72, 420)], OLIVE, bev=7, ang=100)
    shape(img, "rect", (84, 214, 428, 308), (24, 26, 22), (44, 48, 36), r=8, bev=2, hi=0.2)  # the open mouth
    for row, y in enumerate((240, 282)):  # the rounds, standing nose up
        for k in range(6):
            x = 116 + k * 56 + row * 6
            disc(img, x, y, 23, BRASS[0], BRASS[1], bev=3)
            disc(img, x, y, 14, (208, 132, 92), (124, 66, 44), bev=2)
            dot(img, x - 5, y - 6, 4, (255, 224, 190), 220)
    shape(img, "rect", (84, 326, 428, 392), (78, 88, 56), (50, 58, 36), r=6, bev=3)  # the label plate
    for k in range(3):  # three cartridges painted on it
        x = 130 + k * 34
        part(img, [(x, 378), (x, 350), (x + 10, 336), (x + 20, 350), (x + 20, 378)], BRASS, bev=2)
    shape(img, "rect", (258, 346, 400, 356), (214, 208, 180), (170, 164, 140), r=3, bev=0)
    shape(img, "rect", (258, 366, 356, 374), (214, 208, 180), (170, 164, 140), r=3, bev=0)
    shape(img, "rect", (226, 188, 286, 220), STEEL[0], STEEL[1], r=6, bev=3)  # the catch
    for x in (80, 432):
        screw(img, x, 404, 8)
    for pts in ([(94, 458), (186, 440)], [(318, 442), (414, 466)]):  # two loose rounds
        (x0, y0), (x1, y1) = pts
        line(img, pts, 30, INK, 255)
        line(img, pts, 22, BRASS[1], 255)
        line(img, [(x0, y0 - 4), (x1, y1 - 4)], 8, BRASS[0], 255)
        dot(img, x1, y1, 11, (196, 120, 82))
    return fit(img)


def knife():
    """A combat knife, drawn lying flat with its point to the right."""
    img = new(620, 260)
    part(img, [(252, 94), (500, 94), (592, 128), (556, 152), (470, 166), (252, 168)], ((200, 208, 222), (104, 114, 132)), bev=5)  # the blade
    part(img, [(262, 138), (500, 138), (560, 148), (470, 162), (262, 164)], ((232, 238, 248), (150, 160, 178)), bev=2)  # the ground edge
    shape(img, "rect", (276, 112, 462, 124), (70, 78, 94), (124, 134, 152), r=6, bev=1.5, hi=0.2)  # the fuller
    line(img, [(262, 101), (494, 101)], 3.0, (244, 248, 255), 170)
    for k in range(7):  # the saw back
        x = 264 + k * 17
        poly(img, [(x, 94), (x + 11, 80), (x + 15, 94)], fill=(150, 160, 178, 255), outline=INK + (230,), width=1.5)
    part(img, [(228, 62), (252, 62), (258, 200), (222, 200), (232, 132)], STEEL_DARK, bev=4)  # the guard
    part(img, [(64, 100), (230, 92), (230, 168), (64, 164)], ((80, 66, 52), (36, 30, 26)), bev=7)  # the grip
    for k in range(8):  # its wrapping
        x = 74 + k * 19
        line(img, [(x + 16, 97), (x, 164)], 7.0, (30, 24, 20), 215)
        line(img, [(x + 23, 97), (x + 7, 164)], 3.0, (140, 112, 82), 190)
    part(img, [(26, 96), (66, 88), (68, 174), (26, 168), (16, 132)], STEEL_DARK, bev=5)  # the pommel
    disc(img, 42, 132, 11, (30, 34, 42), (14, 16, 20), bev=1.5)
    screw(img, 214, 130, 7)
    dot(img, 528, 128, 4, (255, 255, 255), 230)
    return fit(img, 38.0)


def medicine():
    img = new(SIZE, SIZE)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))  # the handle
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([178 * S, 56 * S, 334 * S, 160 * S], radius=36 * S, outline=INK + (255,), width=34 * S)
    d.rounded_rectangle([183 * S, 61 * S, 329 * S, 155 * S], radius=31 * S, outline=(104, 112, 128, 255), width=24 * S)
    img.alpha_composite(layer)
    body = shape(img, "rect", (48, 124, 464, 438), CASE[0], CASE[1], ang=120, r=40, bev=9)
    shape(img, "rect", (68, 144, 444, 418), (200, 200, 192), (140, 142, 142), ang=120, r=28, bev=4)
    line(img, [(52, 200), (460, 200)], 6.0, (86, 90, 96), 230)  # the seam of the lid
    line(img, [(52, 206), (460, 206)], 3.0, (232, 232, 224), 170)
    shape(img, "ellipse", (168, 214, 344, 390), (232, 232, 224), (170, 172, 170), bev=4)
    cross = [(232, 236), (280, 236), (280, 278), (322, 278), (322, 326), (280, 326), (280, 368), (232, 368), (232, 326), (190, 326), (190, 278), (232, 278)]
    part(img, cross, RED, bev=5, ang=110)
    for x in (112, 360):  # the latches
        shape(img, "rect", (x, 176, x + 40, 232), STEEL[0], STEEL[1], r=7, bev=3.5)
        shape(img, "rect", (x + 8, 208, x + 32, 224), STEEL_DARK[0], STEEL_DARK[1], r=4, bev=2)
    for x, y in ((78, 154), (434, 154), (78, 408), (434, 408)):  # corner guards
        disc(img, x, y, 16, STEEL[0], STEEL[1], bev=3)
        screw(img, x, y, 6)
    speckle(img, body, (96, 84, 64), 26, 4, 70, 4)
    for pts in ([(90, 380), (138, 396)], [(386, 232), (412, 262)]):
        line(img, pts, 2.4, (90, 94, 100), 170)
    return fit(img)


def smoke_bomb():
    img = new(SIZE, SIZE)
    body = shape(img, "rect", (144, 150, 344, 460), OLIVE[0], OLIVE[1], ang=0, r=42, bev=9)
    shape(img, "rect", (166, 168, 196, 440), (168, 180, 132), (120, 132, 92), ang=0, r=15, bev=0)  # the light down its side
    for y in (186, 396):  # rolled ribs
        shape(img, "rect", (136, y, 352, y + 24), (110, 122, 82), (52, 60, 38), ang=90, r=10, bev=3.5)
    shape(img, "rect", (146, 250, 342, 316), YELLOW[0], YELLOW[1], ang=0, r=6, bev=3)
    for k in range(3):
        shape(img, "rect", (176 + k * 50, 268, 206 + k * 50, 298), (40, 38, 32), (24, 22, 20), r=5, bev=0)
    for k in range(5):  # the vents the smoke comes from
        dot(img, 180 + k * 33, 356, 10, (22, 24, 18))
        dot(img, 178 + k * 33, 353, 3, (150, 158, 120), 190)
    speckle(img, body, (58, 44, 26), 60, 7, 120, 7)
    shape(img, "rect", (176, 108, 312, 158), STEEL[0], STEEL[1], ang=0, r=12, bev=5)  # the fuse head
    shape(img, "rect", (206, 66, 282, 114), STEEL_DARK[0], STEEL_DARK[1], ang=0, r=10, bev=4)
    part(img, [(240, 62), (322, 68), (388, 160), (402, 330), (376, 334), (364, 176), (306, 96), (240, 92)], STEEL, bev=4)  # the spoon lever
    line(img, [(372, 180), (386, 318)], 3.0, (230, 236, 246), 160)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))  # the pull ring
    d = ImageDraw.Draw(layer)
    d.ellipse([84 * S, 50 * S, 188 * S, 154 * S], outline=INK + (255,), width=24 * S)
    d.ellipse([88 * S, 54 * S, 184 * S, 150 * S], outline=BRASS[0] + (255,), width=16 * S)
    img.alpha_composite(layer)
    line(img, [(180, 108), (214, 92)], 14, STEEL[1])
    screw(img, 244, 90, 10)
    return fit(img, -14.0)


def tripwire():
    img = new(SIZE, SIZE)
    # the wire, strung from the device out to a peg, and what is left on the spool
    for pts, width in (([(150, 300), (420, 96)], 11), ([(150, 300), (420, 96)], 5)):
        line(img, pts, width, INK if width == 11 else (214, 222, 236), 255)
    shape(img, "ellipse", (386, 62, 462, 138), STEEL_DARK[0], STEEL_DARK[1], bev=5)  # the far peg
    disc(img, 424, 100, 20, STEEL[0], STEEL[1], bev=3)
    screw(img, 424, 100, 9)
    # the charge box
    body = shape(img, "rect", (56, 242, 330, 452), (110, 118, 136), (52, 60, 76), ang=125, r=26, bev=8)
    shape(img, "rect", (78, 264, 308, 430), (168, 138, 72), (108, 84, 44), ang=125, r=16, bev=4)
    hazard_band(img, (90, 386, 296, 416), (196, 164, 60), (34, 32, 30), 24)
    disc(img, 150, 322, 48, STEEL[0], STEEL[1], bev=4)  # the spool
    disc(img, 150, 322, 36, (60, 66, 80), (30, 34, 44), bev=2)
    for r in (28, 21, 14):
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse([(150 - r) * S, (322 - r) * S, (150 + r) * S, (322 + r) * S], outline=(196, 206, 222, 230), width=3 * S)
        img.alpha_composite(layer)
    screw(img, 150, 322, 9)
    shape(img, "rect", (222, 284, 290, 362), (48, 54, 68), (28, 32, 42), r=10, bev=2.5)
    disc(img, 256, 308, 17, (255, 116, 100), (150, 30, 28), bev=2.5)  # the armed light
    dot(img, 250, 302, 5, (255, 220, 210))
    for k in range(3):
        shape(img, "rect", (232, 334 + k * 8, 280, 338 + k * 8), (140, 150, 168), (100, 108, 124), r=2, bev=0)
    for x, y in ((80, 266), (306, 266), (80, 428), (306, 428)):
        screw(img, x, y, 8)
    speckle(img, body, (96, 66, 40), 40, 6, 110, 11)
    return fit(img)


def coms_hacker():
    img = new(SIZE, SIZE)
    line(img, [(352, 168), (420, 50)], 20, INK)  # the aerial
    line(img, [(352, 168), (420, 50)], 11, (150, 160, 178))
    disc(img, 421, 48, 17, (255, 112, 100), (140, 30, 30), bev=2.5)
    for r in (46, 74):
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).arc([(421 - r) * S, (48 - r) * S, (421 + r) * S, (48 + r) * S], -45, 50, fill=(124, 214, 236, 255), width=9 * S)
        img.alpha_composite(layer)
    shape(img, "rect", (332, 140, 374, 178), STEEL[0], STEEL[1], r=7, bev=3)
    body = shape(img, "rect", (62, 164, 448, 438), (100, 108, 124), (40, 46, 60), ang=125, r=30, bev=9)
    shape(img, "rect", (84, 186, 426, 416), (70, 78, 94), (36, 42, 56), ang=125, r=20, bev=4)
    shape(img, "rect", (106, 206, 292, 316), (150, 158, 172), (80, 88, 104), r=12, bev=3)  # the screen
    shape(img, "rect", (118, 218, 280, 304), (18, 66, 60), (6, 26, 28), r=7, bev=1.5, hi=0.15)
    wave = [(124, 262), (146, 262), (158, 238), (172, 290), (186, 250), (198, 272), (214, 226), (232, 292), (244, 262), (274, 262)]
    line(img, wave, 8, (40, 150, 110), 120)
    line(img, wave, 3.5, (120, 255, 170))
    poly(img, [(122, 222), (210, 222), (160, 300), (122, 300)], fill=(255, 255, 255, 20))
    for k in range(5):  # the speaker grille
        shape(img, "rect", (314, 212 + k * 22, 404, 224 + k * 22), (24, 28, 36), (14, 16, 22), r=6, bev=1)
    for x in (140, 216):  # two knobs
        disc(img, x, 366, 29, STEEL[0], STEEL[1], bev=4)
        disc(img, x, 366, 18, STEEL_DARK[0], STEEL_DARK[1], bev=2)
        line(img, [(x, 366), (x + 9, 351)], 4.5, (240, 244, 250))
    for k, colour in enumerate(((255, 96, 84), (240, 190, 80), (110, 236, 150))):
        dot(img, 292 + k * 30, 350, 10, INK)
        dot(img, 292 + k * 30, 350, 7, colour)
    shape(img, "rect", (278, 374, 392, 396), (196, 164, 76), (128, 100, 44), r=5, bev=2)
    for x, y in ((86, 188), (424, 188), (86, 414), (424, 414)):
        screw(img, x, y, 8)
    line(img, [(62, 300), (34, 330), (40, 396), (74, 420)], 14, INK)
    line(img, [(62, 300), (34, 330), (40, 396), (74, 420)], 8, (156, 66, 54))
    speckle(img, body, (150, 160, 176), 30, 5, 70, 5)
    return fit(img)


def night_vision():
    img = new(SIZE, SIZE)
    for pts in ([(70, 214), (30, 170), (96, 116), (180, 116)], [(442, 214), (482, 170), (416, 116), (332, 116)]):  # the straps
        line(img, pts, 36, INK)
        line(img, pts, 26, (62, 66, 54))
        line(img, pts, 4, (120, 126, 100), 200)
    shape(img, "rect", (166, 78, 346, 168), BLACK[0], BLACK[1], r=26, bev=6)  # the head mount
    shape(img, "rect", (210, 96, 302, 128), STEEL_DARK[0], STEEL_DARK[1], r=9, bev=3)
    screw(img, 190, 146, 8)
    screw(img, 322, 146, 8)
    part(img, [(120, 170), (392, 170), (440, 240), (400, 310), (300, 270), (212, 270), (112, 310), (72, 240)], OLIVE, bev=7)  # the housing
    shape(img, "rect", (224, 150, 288, 290), STEEL_DARK[0], STEEL_DARK[1], r=14, bev=4)
    disc(img, 256, 196, 17, STEEL[0], STEEL[1], bev=3)
    dot(img, 256, 196, 7, (255, 92, 80))
    for cx in (148, 364):  # the two tubes, lens toward us
        disc(img, cx, 332, 104, (96, 104, 120), (34, 40, 52), bev=8)
        disc(img, cx, 332, 86, (138, 146, 162), (72, 80, 96), bev=4)
        for k in range(24):  # the knurled focus ring
            a = math.radians(k * 15)
            line(img, [(cx + math.cos(a) * 87, 332 + math.sin(a) * 87), (cx + math.cos(a) * 101, 332 + math.sin(a) * 101)], 5, (20, 22, 28), 200)
        disc(img, cx, 332, 70, (30, 36, 44), (12, 16, 20), bev=3)
        disc(img, cx, 332, 57, LENS[0], LENS[1], bev=4, power=0.9)
        disc(img, cx + 8, 340, 30, (60, 176, 106), (22, 108, 62), bev=0)
        dot(img, cx - 20, 308, 16, (224, 255, 232), 220)
        dot(img, cx + 26, 358, 7, (224, 255, 232), 170)
    return fit(img)


def radar():
    img = new(SIZE, SIZE)
    line(img, [(384, 130), (414, 34)], 20, INK)
    line(img, [(384, 130), (414, 34)], 11, (150, 160, 178))
    disc(img, 415, 32, 15, STEEL[0], STEEL[1], bev=3)
    body = shape(img, "rect", (66, 104, 446, 466), (150, 128, 74), (86, 70, 40), ang=125, r=40, bev=9)
    shape(img, "rect", (88, 126, 424, 444), (112, 98, 60), (70, 60, 36), ang=125, r=28, bev=4)
    disc(img, 256, 262, 130, (156, 164, 180), (62, 70, 86), bev=6)
    disc(img, 256, 262, 112, (24, 92, 58), (6, 34, 26), bev=2, hi=0.15)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for r in (36, 70, 104):
        d.ellipse([(256 - r) * S, (262 - r) * S, (256 + r) * S, (262 + r) * S], outline=(96, 226, 140, 190), width=3 * S)
    d.line([(152 * S, 262 * S), (360 * S, 262 * S)], fill=(96, 226, 140, 150), width=2 * S)
    d.line([(256 * S, 158 * S), (256 * S, 366 * S)], fill=(96, 226, 140, 150), width=2 * S)
    for k in range(16):  # the sweep, fading behind itself
        d.pieslice([(256 - 106) * S, (262 - 106) * S, (256 + 106) * S, (262 + 106) * S], -50 - (k + 1) * 4, -50 - k * 4, fill=(110, 255, 160, max(0, 150 - k * 10)))
    img.alpha_composite(layer)
    line(img, [(256, 262), (256 + 68, 262 - 81)], 5, (190, 255, 214))
    for x, y, r in ((300, 292, 11), (206, 224, 8), (232, 318, 6)):
        dot(img, x, y, r * 1.9, (110, 255, 160), 80)
        dot(img, x, y, r, (200, 255, 218))
    poly(img, [(168, 214), (238, 156), (276, 156), (170, 274)], fill=(255, 255, 255, 24))
    for x in (146, 366):
        disc(img, x, 414, 26, STEEL[0], STEEL[1], bev=4)
        line(img, [(x, 414), (x - 9, 399)], 5, (30, 34, 42))
    shape(img, "rect", (204, 404, 308, 424), (36, 40, 50), (22, 24, 32), r=8, bev=1.5)
    for k in range(4):
        dot(img, 220 + k * 24, 414, 5, (110, 236, 150) if k < 3 else (70, 80, 90))
    for x, y in ((92, 132), (420, 132), (92, 438), (420, 438)):
        screw(img, x, y, 8)
    speckle(img, body, (60, 40, 20), 50, 7, 100, 9)
    return fit(img)


# ------------------------------------------------------------------ the relics
# Few, big shapes: each is brought to hard bands of tone (cel_fit), as the generators and furniture are, so small detail would only turn to noise.
def cel_fit(img, tilt=0.0, bands=(0.0, 0.34, 0.55, 0.76)):
    """Like fit(), but the shading is cut into flat steps: every colour keeps its hue and takes one of four brightnesses (deep, shade, base, light)."""
    if tilt:
        img = img.rotate(tilt, resample=Image.BICUBIC, expand=True)
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    img = img.crop(img.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox())
    k = (ICON - 20) / max(img.size)
    img = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    arr = np.asarray(img, np.float32)
    rgb, alpha = arr[..., :3], arr[..., 3]
    smooth = np.asarray(Image.fromarray(rgb.astype(np.uint8)).filter(ImageFilter.MedianFilter(3)), np.float32)
    weights = np.array([0.299, 0.587, 0.114], np.float32)
    lum = smooth @ weights + 1e-3
    solid = alpha > 200
    low, high = np.percentile(lum[solid], 3), np.percentile(lum[solid], 97)
    t = np.clip((lum - low) / max(high - low, 1.0), 0.0, 1.0)
    level = np.select([t < bands[1], t < bands[2], t < bands[3]], [0, 1, 2], 3)
    tones = np.array([low + (high - low) * v for v in (0.16, 0.42, 0.66, 0.93)], np.float32)
    out = smooth / lum[..., None] * tones[level][..., None]
    grey = (out @ weights)[..., None]
    out = (grey + (out - grey) * 0.86) * 0.94  # a touch muted, like the rest of the night's art
    out = Image.fromarray(np.dstack([np.clip(out, 0, 255), alpha]).astype(np.uint8), "RGBA")
    body = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    body.alpha_composite(out, ((ICON - out.width) // 2, (ICON - out.height) // 2))
    return outlined(body)

def bronze_mask():
    img = new(SIZE, SIZE)
    part(img, [(104, 70), (176, 46), (256, 38), (336, 46), (408, 70), (418, 180), (396, 290), (342, 392), (256, 470), (170, 392), (116, 290), (94, 180)], BRONZE, bev=14, ang=120)
    for side in (-1, 1):  # the ears
        disc(img, 256 + side * 168, 216, 28, BRONZE[0], BRONZE[1], bev=5)
        disc(img, 256 + side * 168, 216, 11, GOLD[0], GOLD[1], bev=2)
        part(img, [(256 + side * 36, 170), (256 + side * 118, 146), (256 + side * 152, 176), (256 + side * 118, 188), (256 + side * 40, 198)], ((228, 170, 108), (150, 94, 54)), bev=6)  # the brow
        part(img, [(256 + side * 40, 214), (256 + side * 80, 196), (256 + side * 128, 212), (256 + side * 82, 240)], ((20, 14, 12), (34, 22, 16)), bev=0)  # the eye
    part(img, [(238, 176), (274, 176), (296, 306), (256, 322), (216, 306)], ((226, 168, 106), (130, 82, 46)), bev=8)  # the nose
    part(img, [(188, 356), (226, 342), (256, 352), (286, 342), (324, 356), (290, 392), (222, 392)], ((36, 20, 14), (50, 30, 20)), bev=0)  # the mouth
    for k in (-1, 0, 1):  # the crest
        a = math.radians(-90 + k * 42)
        line(img, [(256 + math.cos(a) * 48, 136 + math.sin(a) * 44), (256 + math.cos(a) * 88, 136 + math.sin(a) * 80)], 16, (110, 66, 36))
    gem(img, 256, 130, 24, 24, ((136, 232, 204), (30, 120, 108)))
    return cel_fit(img)


def gilded_scarab():
    img = new(SIZE, SIZE)
    for side in (-1, 1):  # six jointed legs
        for pts in ([(80, 206), (150, 148), (176, 108)], [(110, 276), (184, 264), (216, 300)], [(94, 338), (158, 374), (150, 440)]):
            leg = [(256 + side * x, y) for x, y in pts]
            line(img, leg, 34, INK)
            line(img, leg, 22, (190, 142, 56))
    part(img, [(204, 66), (228, 46), (240, 78), (272, 78), (284, 46), (308, 66), (300, 120), (212, 120)], GOLD, bev=7)  # head and horns
    part(img, [(158, 152), (192, 108), (320, 108), (354, 152), (344, 194), (168, 194)], GOLD, bev=10, ang=115)  # the collar plate
    for side in (-1, 1):  # the two wing cases
        wing = [(256 + side * 4, 198), (256 + side * 96, 196), (256 + side * 118, 270), (256 + side * 102, 372), (256 + side * 52, 434), (256 + side * 4, 456)]
        part(img, wing, GOLD, bev=16, ang=110 if side < 0 else 70)
        gem(img, 256 + side * 58, 290, 18, 30, ((118, 214, 240), (22, 94, 146)))
    line(img, [(256, 198), (256, 456)], 10, (74, 48, 14))
    gem(img, 256, 152, 30, 24)
    return cel_fit(img)


def jade_dagger():
    """A ceremonial blade cut from one stone, drawn standing, point up."""
    img = new(SIZE, SIZE)
    part(img, [(256, 20), (314, 108), (300, 190), (322, 232), (298, 316), (214, 316), (190, 232), (212, 190), (198, 108)], JADE, bev=9, ang=20)
    poly(img, [(256, 26), (256, 310), (218, 310), (196, 232), (216, 190), (202, 110)], fill=(190, 250, 216, 105))  # the lit half
    part(img, [(124, 318), (178, 304), (334, 304), (388, 318), (404, 292), (420, 336), (360, 366), (152, 366), (92, 336), (108, 292)], GOLD, bev=9)  # the guard
    gem(img, 256, 336, 26, 20)
    part(img, [(226, 364), (286, 364), (280, 450), (232, 450)], ((104, 60, 42), (48, 28, 20)), bev=9, ang=0)  # the grip
    for y in (384, 414):
        line(img, [(230, y + 14), (282, y)], 14, BRASS[0])
    disc(img, 256, 470, 36, GOLD[0], GOLD[1], bev=8)
    disc(img, 256, 470, 14, JADE[0], JADE[1], bev=2.5)
    return cel_fit(img, -34.0)


def moonstone_orb():
    img = new(SIZE, SIZE)
    shape(img, "rect", (136, 440, 376, 488), BRONZE[0], BRONZE[1], r=14, bev=8)  # the foot
    part(img, [(182, 442), (202, 376), (310, 376), (330, 442)], BRONZE, bev=9)
    ball = disc(img, 256, 222, 166, (226, 236, 255), (62, 80, 152), bev=7, power=0.9, centre=(200, 164))
    swirl = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(swirl)
    d.arc([(150) * S, (158) * S, (370) * S, (318) * S], 15, 165, fill=(190, 214, 255, 255), width=28 * S)
    d.arc([(180) * S, (186) * S, (350) * S, (300) * S], 200, 325, fill=(236, 244, 255, 255), width=20 * S)
    swirl.putalpha(Image.fromarray(np.minimum(np.asarray(swirl.split()[3]), np.asarray(ball))))
    img.alpha_composite(swirl)
    shape(img, "ellipse", (158, 100, 232, 154), (255, 255, 255), (232, 242, 255), bev=0)  # the one shine
    for pts in ([(190, 422), (112, 370), (100, 292), (134, 268), (138, 330), (210, 386)], [(322, 422), (400, 370), (412, 292), (378, 268), (374, 330), (302, 386)], [(230, 424), (240, 356), (256, 334), (272, 356), (282, 424)]):
        part(img, pts, GOLD, bev=7)  # the claws that hold it
    return cel_fit(img)


def obsidian_idol():
    img = new(SIZE, SIZE)
    part(img, [(118, 430), (394, 430), (414, 488), (98, 488)], STONE, bev=10)  # the plinth
    shape(img, "rect", (140, 402, 372, 438), STONE[0], STONE[1], r=7, bev=6)
    # the seated figure: body, arms, head, headdress, cut in big flat faces
    part(img, [(190, 232), (322, 232), (356, 326), (352, 408), (160, 408), (156, 326)], OBSIDIAN, bev=13, ang=125)
    for side in (-1, 1):
        part(img, [(256 + side * 62, 238), (256 + side * 128, 288), (256 + side * 134, 356), (256 + side * 96, 366), (256 + side * 88, 302), (256 + side * 50, 276)], OBSIDIAN, bev=10, ang=120)
        part(img, [(256 + side * 14, 358), (256 + side * 118, 350), (256 + side * 138, 406), (256 + side * 20, 408)], OBSIDIAN, bev=9)
    part(img, [(182, 98), (256, 70), (330, 98), (338, 188), (294, 240), (218, 240), (174, 188)], OBSIDIAN, bev=13, ang=120)
    part(img, [(150, 106), (170, 42), (214, 72), (256, 22), (298, 72), (342, 42), (362, 106), (330, 118), (256, 88), (182, 118)], ((112, 102, 138), (36, 32, 52)), bev=8)
    poly(img, [(256, 76), (186, 102), (178, 186), (214, 226), (224, 140)], fill=(150, 138, 190, 95))  # one lit face of the head
    for side in (-1, 1):
        part(img, [(256 + side * 14, 162), (256 + side * 40, 142), (256 + side * 70, 154), (256 + side * 42, 178)], ((255, 216, 120), (236, 150, 36)), bev=0)
    part(img, [(220, 202), (256, 190), (292, 202), (272, 218), (240, 218)], ((18, 16, 24), (30, 26, 40)), bev=0)
    gem(img, 256, 298, 24, 28, ((255, 200, 100), (180, 92, 20)))
    return cel_fit(img)


def ruby_chalice():
    img = new(SIZE, SIZE)
    shape(img, "ellipse", (140, 416, 372, 486), GOLD[0], GOLD[1], bev=10)  # the foot
    part(img, [(234, 280), (278, 280), (270, 344), (294, 436), (218, 436), (242, 344)], GOLD, bev=12, ang=0)  # the stem
    shape(img, "ellipse", (208, 322, 304, 376), GOLD[0], GOLD[1], bev=9)
    bowl = [(112, 100), (400, 100), (392, 168), (360, 232), (310, 272), (284, 292), (228, 292), (202, 272), (152, 232), (120, 168)]
    part(img, bowl, GOLD, bev=16, ang=15)
    poly(img, [(142, 112), (180, 112), (194, 196), (232, 272), (206, 260), (162, 214), (142, 164)], fill=(255, 238, 168, 205))  # the shine down its side
    line(img, [(128, 214), (256, 228), (384, 214)], 14, (150, 104, 34))  # the band
    gem(img, 256, 170, 34, 38)
    for side in (-1, 1):
        gem(img, 256 + side * 86, 162, 17, 22)
    shape(img, "ellipse", (110, 66, 402, 132), GOLD[0], GOLD[1], bev=8)  # the lip
    shape(img, "ellipse", (132, 78, 380, 120), (118, 26, 42), (132, 30, 48), bev=0)  # the wine
    line(img, [(170, 94), (234, 87)], 8, (236, 132, 150))
    return cel_fit(img)

# ------------------------------------------------------------------ in the world
def world_canvas(w, h, pad=20):
    return new(w + pad * 2, h + pad * 2), pad


def as_prop(img):
    """The furniture's and the generators' finish: night tint, hard bands of tone, the ink and the floor shadow."""
    done = finish(img)
    return cel(done.resize((round(done.width / GAME_PPM), round(done.height / GAME_PPM)), Image.LANCZOS))


def turret_base():
    img, p = world_canvas(124, 124)
    c = p + 62
    octagon = [(c + math.cos(math.radians(22.5 + k * 45)) * 64, c + math.sin(math.radians(22.5 + k * 45)) * 64) for k in range(8)]
    part(img, octagon, ((104, 112, 128), (48, 56, 70)), bev=4, ang=135)
    for k in range(8):  # warning paint round the deck
        a = math.radians(k * 45)
        if k % 2 == 0:
            poly(img, [(c + math.cos(a - 0.2) * 44, c + math.sin(a - 0.2) * 44), (c + math.cos(a - 0.17) * 56, c + math.sin(a - 0.17) * 56), (c + math.cos(a + 0.17) * 56, c + math.sin(a + 0.17) * 56), (c + math.cos(a + 0.2) * 44, c + math.sin(a + 0.2) * 44)], fill=(186, 152, 66, 255), outline=(30, 28, 24, 255), width=1.5)
        else:
            disc(img, c + math.cos(a) * 50, c + math.sin(a) * 50, 4.5, (190, 196, 206), (96, 102, 116), bev=1)
    disc(img, c, c, 40, (150, 158, 172), (62, 70, 86), bev=3.5)  # the bearing ring
    disc(img, c, c, 33, (36, 40, 50), (22, 26, 34), bev=1.5)
    for k in range(16):
        a = math.radians(k * 22.5 + 11)
        dot(img, c + math.cos(a) * 36.5, c + math.sin(a) * 36.5, 1.8, (28, 32, 40))
    line(img, [(c - 52, c + 26), (c - 34, c + 24), (c - 22, c + 12)], 4.0, (28, 30, 36))  # the power cable
    return silhouette(as_prop(img))[0]


def turret_head(broken=False):
    """Facing right, on a square whose middle is the pivot. Shown at 0.25, the muzzle reaches about 23 world px out (Turret.BARREL is 22)."""
    side = 200
    img, p = world_canvas(side, side)
    c = p + side / 2
    for y in (-11, 11):  # twin barrels in a cooling jacket
        shape(img, "rect", (c + 22, c + y - 6.5, c + 88, c + y + 6.5), (150, 158, 174), (70, 78, 94), ang=90, r=4, bev=2.2)
        shape(img, "rect", (c + 80, c + y - 8.5, c + 92, c + y + 8.5), (96, 104, 120), (44, 50, 64), ang=90, r=3, bev=2)
        dot(img, c + 90, c + y, 3.4, (12, 14, 18))
    shape(img, "rect", (c + 28, c - 18, c + 52, c + 18), (92, 100, 116), (46, 52, 66), ang=90, r=4, bev=2)
    for k in range(3):
        line(img, [(c + 33 + k * 7, c - 14), (c + 33 + k * 7, c + 14)], 2.4, (22, 24, 30), 220)
    # the housing: the generators' worn plant yellow
    part(img, [(c - 34, c - 30), (c + 18, c - 30), (c + 34, c - 16), (c + 34, c + 16), (c + 18, c + 30), (c - 34, c + 30), (c - 44, c + 18), (c - 44, c - 18)], ((176, 144, 76), (108, 86, 44)), bev=4, ang=135)
    shape(img, "rect", (c - 26, c - 20, c + 14, c + 20), (96, 104, 120), (52, 60, 76), ang=135, r=6, bev=2.5)  # the top hatch
    for k in range(4):
        line(img, [(c - 20, c - 12 + k * 8), (c - 2, c - 12 + k * 8)], 2.6, (26, 28, 36), 220)
    disc(img, c + 8, c, 9, (150, 158, 172), (70, 76, 92), bev=1.8)  # the sensor eye: always dark, so nobody can tell from it whether it is on
    disc(img, c + 9, c, 5.5, (40, 62, 76), (10, 16, 22), bev=0)
    dot(img, c + 7, c - 2, 1.8, (170, 200, 214), 220)
    shape(img, "rect", (c - 56, c - 22, c - 38, c + 22), (112, 124, 86), (62, 72, 48), ang=135, r=5, bev=2.5)  # the ammunition can
    line(img, [(c - 40, c + 24), (c - 20, c + 36), (c + 6, c + 30)], 5.0, (150, 114, 52), 255)  # the belt feed
    for k in range(6):
        dot(img, c - 34 + k * 7, c + 28 + (4 if k in (2, 3) else 1), 2.0, (222, 188, 100))
    hazard_band(img, (c - 52, c - 6, c - 42, c + 6), (196, 164, 60), (34, 32, 30), 8)
    for x, y in ((-30, -24), (-30, 24), (18, -23), (18, 23)):
        screw(img, c + x, c + y, 3.4)
    if broken:
        for cx, cy, r in ((c - 8, c - 6, 24), (c + 40, c + 10, 16)):
            for k in range(6, 0, -1):
                dot(img, cx, cy, r * k / 6, (14, 12, 12), 48)
        poly(img, [(c - 30, c - 26), (c - 10, c - 8), (c - 18, c - 4), (c + 6, c + 14), (c - 4, c + 12), (c + 12, c + 28), (c - 14, c + 8), (c - 6, c + 6), (c - 24, c - 10), (c - 16, c - 12)], fill=(10, 10, 14, 255), outline=(206, 170, 90, 255), width=1.4)
        for x, y, r in ((22, -12, 4), (-36, 8, 3.5), (46, -10, 3)):
            dot(img, c + x, c + y, r + 1.6, (190, 196, 206), 230)
            dot(img, c + x, c + y, r, (10, 10, 14))
    sprite = as_prop(img)
    a = np.array(sprite)
    a[..., 3] = np.where(a[..., 3] >= 200, a[..., 3], 0)  # no floor shadow of its own: it would turn with the gun
    return Image.fromarray(a, "RGBA")


def coms_hacker_world():
    img, p = world_canvas(96, 72)

    def box(x0, y0, x1, y1):
        return (p + x0, p + y0, p + x1, p + y1)

    shape(img, "rect", box(0, 8, 84, 72), (96, 104, 120), (42, 48, 62), ang=135, r=9, bev=4)
    shape(img, "rect", box(6, 14, 78, 66), (70, 78, 94), (36, 42, 56), ang=135, r=6, bev=2)
    shape(img, "rect", box(11, 20, 46, 44), (20, 70, 62), (8, 30, 30), r=3, bev=1)
    line(img, [(p + 14, p + 32), (p + 20, p + 32), (p + 24, p + 24), (p + 29, p + 40), (p + 34, p + 29), (p + 38, p + 32), (p + 43, p + 32)], 2.0, (130, 255, 176))
    for k in range(4):
        shape(img, "rect", box(52, 21 + k * 8, 73, 25 + k * 8), (22, 26, 34), (14, 16, 22), r=2, bev=0)
    for x in (19, 36):
        disc(img, p + x, p + 56, 7, (150, 158, 172), (72, 80, 96), bev=1.6)
        line(img, [(p + x, p + 56), (p + x + 3, p + 51)], 1.6, (240, 244, 250))
    disc(img, p + 66, p + 56, 7, (150, 158, 172), (66, 72, 88), bev=1.4)  # the lamp's socket
    disc(img, p + 66, p + 56, 4.5, (46, 20, 22), (24, 10, 12), bev=0)
    for x, y in ((9, 17), (75, 17), (9, 63), (75, 63)):
        screw(img, p + x, p + y, 2.8)
    shape(img, "rect", box(66, 2, 80, 14), (150, 158, 172), (72, 80, 96), r=3, bev=1.6)  # the aerial's foot, and the aerial
    line(img, [(p + 73, p + 8), (p + 96, p - 14)], 5.0, (40, 44, 54))
    line(img, [(p + 73, p + 8), (p + 96, p - 14)], 2.4, (170, 178, 194))
    dot(img, p + 96, p - 14, 3.6, (196, 204, 218))
    return silhouette(as_prop(img))[0]


def tripwire_peg():
    img, p = world_canvas(36, 36)
    c = p + 18
    disc(img, c, c, 18, (120, 128, 144), (50, 58, 72), bev=3)
    disc(img, c, c, 12, (176, 144, 76), (108, 84, 44), bev=2)
    disc(img, c, c, 6.5, (170, 178, 192), (84, 92, 108), bev=1.6)
    line(img, [(c - 3.6, c + 2), (c + 3.6, c - 2)], 2.0, INK, 230)
    for k in range(3):
        a = math.radians(90 + k * 120)
        dot(img, c + math.cos(a) * 15, c + math.sin(a) * 15, 2.0, (190, 196, 208))
    return silhouette(as_prop(img))[0]


def smoke_puff(size=192, seed=3):
    """A billow: a soft ball built of round lobes, lit from the top left, in a few bands of tone like the rest."""
    rng = random.Random(seed)
    lobes = [(0.0, 0.0, 0.30)] + [(math.cos(k * math.tau / 8 + rng.uniform(-0.2, 0.2)) * 0.25, math.sin(k * math.tau / 8 + rng.uniform(-0.2, 0.2)) * 0.25, rng.uniform(0.15, 0.2)) for k in range(8)]
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float32)
    nx, ny = xs / size - 0.5, ys / size - 0.5
    height = np.zeros((size, size), np.float32)
    light = np.zeros((size, size), np.float32)
    for lx, ly, r in lobes:
        d2 = ((nx - lx) ** 2 + (ny - ly) ** 2) / (r * r)
        z = np.sqrt(np.clip(1.0 - d2, 0.0, 1.0)) * r
        top = z > height
        lam = np.clip((-(nx - lx) - (ny - ly)) / r * 0.5 + z / r * 0.62, 0.0, 1.0)
        light = np.where(top, lam, light)
        height = np.maximum(height, z)
    wobble = noise((size, size), 14, 0.5, seed) + noise((size, size), 6, 0.22, seed + 1)
    bands = np.floor(np.clip(light + wobble * 0.16, 0.0, 0.999) * 4) / 3.0
    tone = np.asarray(Image.fromarray((np.clip(bands, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255.0
    rgb = np.array([82, 90, 106], np.float32) * (1 - tone)[..., None] + np.array([186, 192, 202], np.float32) * tone[..., None]
    alpha = np.clip(height / 0.09 + wobble * 0.25 * (height > 0), 0.0, 1.0) * (height > 0)
    out = np.dstack([rgb, alpha * 255]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA").filter(ImageFilter.GaussianBlur(1.0))


GEAR = {
    "ammo/ammo_box": ammo_box, "knife/knife": knife, "medicine/medicine": medicine, "smoke_bomb/smoke_bomb": smoke_bomb, "tripwire/tripwire": tripwire,
    "coms_hacker/coms_hacker": coms_hacker, "night_vision/night_vision": night_vision, "radar/radar": radar,
    "artifacts/icons/bronze_mask": bronze_mask, "artifacts/icons/gilded_scarab": gilded_scarab, "artifacts/icons/jade_dagger": jade_dagger,
    "artifacts/icons/moonstone_orb": moonstone_orb, "artifacts/icons/obsidian_idol": obsidian_idol, "artifacts/icons/ruby_chalice": ruby_chalice,
}
WORLD = {
    "game/turrets/art/turret_base": turret_base, "game/turrets/art/turret_head": turret_head, "game/turrets/art/turret_head_broken": lambda: turret_head(True),
    "game/items/coms_hacker/coms_hacker_world": coms_hacker_world, "game/items/tripwire/tripwire_peg": tripwire_peg, "game/gadgets/art/smoke_puff": smoke_puff,
}


def main():
    only = [a for a in sys.argv[2:]]
    made = []
    for table, base in ((GEAR, ITEMS), (WORLD, ROOT)):
        for name, draw in table.items():
            if only and not any(o in name for o in only):
                continue
            path = base / (name + ".png")
            path.parent.mkdir(parents=True, exist_ok=True)
            sprite = draw()
            sprite.save(path)
            made.append((name, sprite))
            print(name, sprite.size)
    if len(sys.argv) > 1:  # a preview sheet
        columns = 7
        sheet = Image.new("RGBA", (columns * 276, ((len(made) + columns - 1) // columns) * 276), (30, 36, 50, 255))
        for i, (_, sprite) in enumerate(made):
            sheet.alpha_composite(sprite, ((i % columns) * 276 + (276 - sprite.width) // 2, (i // columns) * 276 + (276 - sprite.height) // 2))
        sheet.save(Path(sys.argv[1]) / "gear_sheet.png")


if __name__ == "__main__":
    main()
