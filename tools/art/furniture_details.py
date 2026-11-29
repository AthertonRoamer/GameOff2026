"""The finishing touches on the furniture, to the level of the guns and the generators: the bolts, seams, hardware, labels, wear and the things left lying
on top. One function per piece, drawn over it just before it is finished (make_furniture.py and make_props.py call dress()). Everything stays inside the
piece's own outline, so its size, its collision and the rooms laid out with it do not change. Coordinates are the drawing's own: o is the pad round the
body, w and h the body.

To try a piece without these, comment its line out of DRESSING.
"""
import math

from PIL import Image, ImageDraw

BRASS = ((214, 176, 92), (140, 104, 46))
STEEL = ((176, 184, 198), (92, 100, 116))
DARK = ((64, 70, 84), (28, 32, 42))
PAPER = ((228, 225, 212), (190, 186, 170))
RED = ((178, 82, 68), (112, 44, 38))
YELLOW = ((206, 172, 82), (140, 108, 48))
INK = (22, 24, 30)


class Brush:
    """make_props' brushes (passed in, as make_props itself calls this), and the small things made of them."""

    def __init__(self, p, img):
        self.p, self.img = p, img

    def box(self, x0, y0, x1, y1, colours, r=2, bev=1.5, ang=120, rot=0.0):
        self.p.shape(self.img, "rect", (x0, y0, x1, y1), colours[0], colours[1], ang=ang, r=r, bev=bev, rot=rot)

    def disc(self, x, y, r, colours, bev=1.5):
        self.p.disc(self.img, x, y, r, colours[0], colours[1], bev=bev)

    def line(self, pts, width, colour, alpha=255):
        self.p.line(self.img, pts, width, colour, alpha)

    def dot(self, x, y, r, colour, alpha=255):
        self.p.dot(self.img, x, y, r, colour, alpha)

    def text(self, x, y, s, size, colour):
        self.p.text(self.img, x, y, s, size, colour)

    def ring(self, x, y, r, width, colour, alpha=255, start=0, end=360):
        layer = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        S = self.p.S
        ImageDraw.Draw(layer).arc([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], start, end, fill=colour + (alpha,), width=max(1, int(width * S)))
        self.img.alpha_composite(layer)

    def bolt(self, x, y, r=4.0):
        self.dot(x + 0.8, y + 1.0, r + 0.6, INK, 150)
        self.disc(x, y, r, STEEL, bev=1.0)
        self.line([(x - r * 0.55, y + r * 0.35), (x + r * 0.55, y - r * 0.35)], 1.4, INK, 230)

    def corners(self, x0, y0, x1, y1, inset=10, r=4.0):
        for x in (x0 + inset, x1 - inset):
            for y in (y0 + inset, y1 - inset):
                self.bolt(x, y, r)

    def seam(self, pts, width=2.0):
        """The gap between two panels: a dark line with the lit lip of the next one under it."""
        self.line(pts, width, INK, 185)
        self.line([(x + 1.4, y + 1.6) for x, y in pts], width * 0.7, (226, 232, 244), 80)

    def slots(self, x0, y0, x1, y1, n, upright=False):
        """Vent slots."""
        for k in range(n):
            if upright:
                x = x0 + (x1 - x0) * (k + 0.5) / n
                self.line([(x, y0), (x, y1)], 3.2, INK, 230)
                self.line([(x + 2.4, y0), (x + 2.4, y1)], 1.4, (214, 220, 234), 110)
            else:
                y = y0 + (y1 - y0) * (k + 0.5) / n
                self.line([(x0, y), (x1, y)], 3.2, INK, 230)
                self.line([(x0, y + 2.4), (x1, y + 2.4)], 1.4, (214, 220, 234), 110)

    def plate(self, x0, y0, x1, y1, colours=PAPER):
        """A label or a maker's plate, with two lines of writing."""
        self.box(x0, y0, x1, y1, colours, r=2, bev=1.0)
        h = y1 - y0
        self.line([(x0 + 4, y0 + h * 0.36), (x1 - 4, y0 + h * 0.36)], 2.0, INK, 190)
        self.line([(x0 + 4, y0 + h * 0.68), (x0 + (x1 - x0) * 0.66, y0 + h * 0.68)], 2.0, INK, 150)

    def led(self, x, y, colour, r=3.2):
        self.dot(x, y, r + 1.8, INK)
        self.dot(x, y, r, colour)
        self.dot(x - r * 0.3, y - r * 0.35, r * 0.36, (255, 255, 255), 215)

    def handle(self, x0, y0, x1, y1):
        """A bar handle on two posts."""
        self.box(x0 - 2, y0 - 2, x1 + 2, y1 + 3, ((20, 22, 28), (20, 22, 28)), r=3, bev=0)
        self.box(x0, y0, x1, y1, STEEL, r=3, bev=1.6, ang=90)

    def stain(self, x, y, r, colour, alpha=60):
        for k in range(4, 0, -1):
            self.dot(x + (k % 2) * r * 0.12, y - (k % 3) * r * 0.08, r * k / 4, colour, int(alpha / 2.2))

    def scratch(self, x, y, dx, dy, colour=(232, 226, 210), alpha=105):
        self.line([(x, y), (x + dx, y + dy)], 1.3, colour, alpha)

    def sheet(self, x, y, w, h, rot=0.0, lines=3):
        self.box(x, y, x + w, y + h, PAPER, r=1, bev=0.8, rot=rot)
        a = math.radians(rot)
        cx, cy = x + w / 2, y + h / 2
        for k in range(lines):
            ly = -h / 2 + h * (k + 1) / (lines + 1)
            pts = [(cx + lx * math.cos(a) - ly * math.sin(a), cy + lx * math.sin(a) + ly * math.cos(a)) for lx in (-w * 0.34, w * (0.34 if k % 2 == 0 else 0.16))]
            self.line(pts, 1.5, (96, 98, 112), 190)

    def mug(self, x, y, colours=((222, 222, 214), (140, 142, 150))):
        self.ring(x + 11, y + 2, 6, 3.4, (170, 172, 176))
        self.disc(x, y, 11, colours, bev=1.6)
        self.disc(x, y, 7, ((78, 50, 32), (40, 24, 16)), bev=0)
        self.dot(x - 2.5, y - 2.5, 1.8, (206, 170, 130), 200)

    def pen(self, x, y, dx, dy, colour=(70, 110, 170)):
        self.line([(x, y), (x + dx, y + dy)], 4.4, INK)
        self.line([(x, y), (x + dx * 0.8, y + dy * 0.8)], 2.6, colour)
        self.line([(x + dx * 0.8, y + dy * 0.8), (x + dx, y + dy)], 2.0, (200, 206, 216))


# ------------------------------------------------------------------ the office and the break room
def desk(b, o, w, h, monitors=1):
    for x in (o + w / 2 - 60, o + w / 2 + 60) if monitors > 1 else (o + w / 2 + 14,):  # cables to the grommet at the back
        b.line([(x, o + 40), (x + 8, o + 22), (x + 4, o + 10)], 3.0, INK, 235)
        b.disc(x + 4, o + 10, 5.5, DARK, bev=1)
    ky = o + h - 70
    for row in range(3):  # keys
        for k in range(11):
            b.box(o + w / 2 - 40 + k * 7.4, ky + 4 + row * 6.4, o + w / 2 - 34.6 + k * 7.4, ky + 8.6 + row * 6.4, ((124, 132, 148), (80, 88, 104)), r=1, bev=0.5)
    if monitors == 1:
        b.disc(o + 34, o + 34, 17, ((92, 110, 92), (44, 58, 48)), bev=2.2)  # a desk lamp
        b.disc(o + 34, o + 34, 7, ((246, 222, 150), (196, 160, 90)), bev=0.8)
        b.line([(o + 46, o + 30), (o + 72, o + 22)], 5.0, INK)
        b.line([(o + 46, o + 30), (o + 72, o + 22)], 2.6, STEEL[0])
        b.box(o + w - 80, o + 14, o + w - 26, o + 52, DARK, r=5, bev=2)  # the phone
        b.box(o + w - 76, o + 18, o + w - 62, o + 48, ((88, 96, 112), (44, 50, 64)), r=6, bev=1.6)
        for row in range(3):
            for k in range(3):
                b.dot(o + w - 54 + k * 9, o + 24 + row * 9, 2.4, (198, 204, 214))
    b.box(o + 78, o + h - 62, o + 102, o + h - 38, YELLOW, r=1, bev=0.8, rot=9)  # a sticky note
    b.pen(o + 36, o + h - 24, 46, -4)
    b.ring(o + w - 70, o + h - 28, 12, 2.0, (96, 66, 44), 120)  # where a mug has stood
    for x, y in ((o + 12, o + 12), (o + w - 12, o + h - 12)):
        b.dot(x, y, 2.6, INK, 150)


def chair_office(b, o, w, h):
    c = o + w / 2
    b.ring(c, c - 4, w * 0.25, 1.8, INK, 150)
    b.ring(c, c - 4, w * 0.25 - 3, 1.2, (190, 204, 236), 90, 180, 320)
    for a in range(5):
        ang = math.radians(a * 72 + 18)
        b.dot(c + math.cos(ang) * w * 0.46, c + math.sin(ang) * w * 0.46, 2.0, (150, 158, 172))
    for sx in (-1, 1):
        b.line([(c + sx * w * 0.4 - 1, c - 13), (c + sx * w * 0.4 - 1, c + 15)], 2.4, (150, 160, 184), 190)
    b.line([(c - w * 0.28, c + w * 0.38), (c + w * 0.28, c + w * 0.38)], 1.8, INK, 150)


def chair_plain(b, o, w, h):
    for k in range(1, 4):
        b.seam([(o + 11, o + 4 + k * (h - 26) / 4), (o + w - 11, o + 4 + k * (h - 26) / 4)], 1.6)
    for x in (o + 17, o + w - 17):
        b.bolt(x, o + 13, 3.2)
        b.bolt(x, o + h - 13, 3.2)
    b.scratch(o + 22, o + 40, 26, 8)


def table_rect(b, o, w, h):
    for k in range(1, 4):
        b.seam([(o + 11, o + 8 + k * (h - 16) / 4), (o + w - 11, o + 8 + k * (h - 16) / 4)])
    for x0 in (o + 2, o + w - 24):  # steel caps on the corners
        for y0 in (o + 2, o + h - 24):
            b.box(x0, y0, x0 + 22, y0 + 22, DARK, r=4, bev=1.8)
            b.bolt(x0 + 11, y0 + 11, 3.6)
    b.ring(o + w * 0.24, o + h * 0.36, 14, 2.4, (92, 60, 36), 170)
    b.ring(o + w * 0.24 + 7, o + h * 0.36 + 9, 14, 1.8, (92, 60, 36), 110, 20, 250)
    b.sheet(o + w * 0.58, o + h * 0.24, 46, 58, -11)
    b.mug(o + w * 0.8, o + h * 0.62)
    for x, y, dx, dy in ((o + 60, o + h - 40, 44, -9), (o + w * 0.46, o + h * 0.68, 30, 6), (o + w * 0.72, o + 34, 26, -4)):
        b.scratch(x, y, dx, dy)


def table_round(b, o, w, h):
    c = o + w / 2
    for r, s, e in ((w * 0.36, 20, 190), (w * 0.28, 160, 340), (w * 0.2, 300, 110)):
        b.ring(c + 3, c - 2, r, 1.8, (86, 54, 30), 150, s, e)
    for k in range(4):
        a = math.radians(k * 90 + 45)
        b.bolt(c + math.cos(a) * 20, c + math.sin(a) * 20, 3.4)
    b.mug(c + w * 0.2, c + w * 0.18)
    b.sheet(c - w * 0.34, c - w * 0.08, 34, 42, 18)


def couch(b, o, w, h):
    cw = (w - 100) / 3
    for i in range(3):
        x0 = o + 46 + i * (cw + 4)
        b.ring(x0 + cw / 2, o + 62, 6.5, 1.6, INK, 170)
        b.line([(x0 + 9, o + 26), (x0 + cw - 9, o + 26)], 1.5, (170, 184, 222), 120)  # the piping
        b.line([(x0 + 9, o + h - 61), (x0 + cw - 9, o + h - 61)], 1.5, INK, 130)
        b.line([(x0 + 16, o + 40), (x0 + 28, o + 52)], 1.8, INK, 90)  # creases round the button
        b.line([(x0 + cw - 16, o + 86), (x0 + cw - 30, o + 74)], 1.8, INK, 90)
    for sx in (o + 23, o + w - 23):
        b.line([(sx, o + 24), (sx, o + h - 42)], 1.6, INK, 140)
        b.dot(sx, o + 22, 2.6, BRASS[0])
        b.dot(sx, o + h - 40, 2.6, BRASS[0])
    b.box(o + 52, o + 30, o + 104, o + 82, ((130, 138, 98), (78, 86, 58)), r=12, bev=3, rot=14)  # a cushion thrown down
    b.line([(o + 66, o + 48), (o + 92, o + 66)], 1.6, INK, 120)


def locker_bank(b, o, w, h):
    uw = w / 3
    for i in range(3):
        x0 = o + i * uw
        b.plate(x0 + 18, o + 28, x0 + uw - 18, o + 48)
        b.slots(x0 + 18, o + 60, x0 + uw - 18, o + 84, 3)
        b.disc(x0 + uw - 22, o + h - 22, 7, BRASS, bev=1.2)  # the lock
        b.line([(x0 + uw - 22, o + h - 26), (x0 + uw - 22, o + h - 18)], 2.0, INK)
        b.corners(x0 + 4, o + 16, x0 + uw - 4, o + h - 4, inset=7, r=2.6)
    b.stain(o + uw * 1.4, o + h - 26, 13, (110, 70, 40), 90)
    b.scratch(o + uw * 2.2, o + 92, 30, 12)


def vending(b, o, w, h):
    cans = ((176, 72, 62), (206, 172, 82), (84, 128, 166), (112, 150, 96))
    for k in range(7):
        b.box(o + 14 + k * 20, o + 7, o + 28 + k * 20, o + 16, (cans[k % 4], tuple(v // 2 for v in cans[k % 4])), r=2, bev=0.8)
    b.box(o + 22, o + 36, o + w - 22, o + h - 30, ((58, 66, 84), (36, 42, 56)), r=6, bev=2)
    b.box(o + 30, o + h / 2 - 6, o + w - 30, o + h / 2 + 28, ((152, 62, 56), (96, 36, 34)), r=4, bev=1.6)  # the sign
    b.text(o + w / 2, o + h / 2 + 11, "DRINKS", 24, (236, 232, 220))
    b.slots(o + 40, o + 44, o + w - 40, o + 70, 3)
    b.box(o + w - 70, o + h - 24, o + w - 40, o + h - 14, DARK, r=2, bev=1)  # the coin slot
    b.line([(o + w - 64, o + h - 19), (o + w - 46, o + h - 19)], 2.4, BRASS[0])
    b.led(o + 40, o + h - 19, (236, 180, 76))
    b.corners(o + 6, o + 22, o + w - 6, o + h - 6, inset=8, r=3.6)


def fridge(b, o, w, h):
    b.seam([(o + w / 2, o + 18), (o + w / 2, o + h - 50)])
    b.slots(o + 28, o + h - 42, o + w - 28, o + h - 12, 4)
    for x in (o + 14, o + w - 34):
        b.box(x, o + 20, x + 20, o + 30, STEEL, r=2, bev=1.4)  # the hinges
        b.bolt(x + 10, o + 25, 2.6)
    b.plate(o + w / 2 + 14, o + 40, o + w - 22, o + 58, ((92, 112, 150), (50, 66, 98)))
    b.sheet(o + 22, o + 44, 34, 40, -8)
    for x, y, col in ((o + 38, o + 46, (196, 76, 66)), (o + 66, o + 74, (214, 176, 80)), (o + 30, o + 100, (90, 140, 170))):
        b.disc(x, y, 5, (col, tuple(v // 2 for v in col)), bev=1)  # magnets
    b.stain(o + w - 44, o + 92, 12, (96, 90, 80), 70)


def filing_cabinet(b, o, w, h):
    b.plate(o + 30, o + 20, o + w - 30, o + 36)
    b.disc(o + w - 18, o + 26, 5.5, BRASS, bev=1)
    b.line([(o + w - 18, o + 23), (o + w - 18, o + 29)], 1.6, INK)
    for y in (o + 56, o + 92):  # the top is pressed into panels (they stand in rows, so nothing loose is left on them to repeat)
        b.seam([(o + 14, y), (o + w - 14, y)])
    b.handle(o + 36, o + 70, o + w - 36, o + 77)
    b.scratch(o + 22, o + 104, 28, 7)
    b.corners(o + 4, o + 14, o + w - 4, o + h - 4, inset=6, r=2.6)


def electrical_cabinet(b, o, w, h):
    b.seam([(o + w / 2, o + 20), (o + w / 2, o + h - 7)])
    for y in (o + 28, o + h - 22):
        for x in (o + 6, o + w - 16):
            b.box(x, y, x + 10, y + 12, STEEL, r=2, bev=1.2)  # the hinges
    for x in (o + 24, o + w / 2 + 12):
        b.slots(x, o + 54, x + 54, o + h - 12, 3)
    for x, col in ((o + 36, (236, 96, 80)), (o + 66, (240, 186, 76)), (o + 96, (110, 214, 140))):
        b.led(x, o + 32, col)
    cx, cy = o + w - 46, o + 40
    b.p.poly(b.img, [(cx, cy - 18), (cx + 19, cy + 14), (cx - 19, cy + 14)], fill=(214, 180, 70, 255), outline=(24, 22, 18, 255), width=2.4)
    b.p.poly(b.img, [(cx + 3, cy - 10), (cx - 6, cy + 2), (cx, cy + 2), (cx - 4, cy + 11), (cx + 7, cy - 3), (cx + 1, cy - 3)], fill=(24, 22, 18, 255))
    b.handle(o + w / 2 - 12, o + 34, o + w / 2 - 5, o + 54)


# ------------------------------------------------------------------ the workshop, the kitchen, the quarters
def workbench(b, o, w, h):
    for k in range(1, 4):
        b.seam([(o + 9, o + 6 + k * (h - 12) / 4), (o + w - 9, o + 6 + k * (h - 12) / 4)], 1.6)
    b.stain(o + 150, o + h - 44, 26, (30, 22, 14), 120)
    b.corners(o, o, o + w, o + h, inset=9, r=3.6)
    b.handle(o + 20, o + 52, o + 54, o + 58)  # the vice's bar
    b.line([(o + 70, o + h - 34), (o + 118, o + h - 48)], 11, INK)  # a screwdriver
    b.line([(o + 70, o + h - 34), (o + 94, o + h - 41)], 8, RED[0])
    b.line([(o + 94, o + h - 41), (o + 118, o + h - 48)], 3.6, STEEL[0])
    b.line([(o + 150, o + h - 22), (o + 206, o + h - 40)], 10, INK)  # a hammer
    b.line([(o + 150, o + h - 22), (o + 206, o + h - 40)], 6.5, (178, 128, 80))
    b.box(o + 196, o + h - 58, o + 216, o + h - 22, DARK, r=3, bev=2, rot=-17)
    for k, (x, y) in enumerate(((226, 38), (240, 60), (258, 40), (276, 58), (290, 38))):
        b.ring(o + x, o + y, 4.6, 3.0, (178, 186, 200) if k % 2 else (214, 176, 92))
    b.pen(o + w - 90, o + h - 30, 34, -8, (196, 160, 70))


def bench(b, o, w, h):
    for x in (o + 18, o + w - 18):
        for k in range(3):
            b.bolt(x, o + 6 + (k + 0.42) * (h - 12) / 3, 3.4)
    for k in range(3):
        y = o + 6 + (k + 0.45) * (h - 12) / 3
        b.line([(o + 40 + k * 22, y - 3), (o + 128 + k * 30, y - 2)], 1.4, (86, 56, 32), 160)
        b.line([(o + 170 - k * 16, y + 4), (o + 250 - k * 8, y + 5)], 1.4, (86, 56, 32), 140)
        b.ring(o + 80 + k * 76, y, 4.5, 1.6, (86, 56, 32), 190)
    b.scratch(o + 190, o + 26, 40, 10)


def bin_round(b, o, w, h):
    c = o + w / 2
    for k in range(8):
        a = math.radians(k * 45 + 22)
        b.dot(c + math.cos(a) * (w / 2 - 4.5), c + math.sin(a) * (w / 2 - 4.5), 2.2, (196, 204, 216))
    b.handle(c - 17, c - 4, c + 17, c + 4)
    b.ring(c, c, w / 2 - 14, 1.8, INK, 150)
    b.stain(c + 14, c + 16, 9, (104, 70, 44), 90)


def plant(b, o, w, h):
    c = o + w / 2
    for k in range(9):
        a = math.radians(k * 40 + 10)
        b.line([(c + math.cos(a) * 12, c + math.sin(a) * 12), (c + math.cos(a) * w * 0.4, c + math.sin(a) * w * 0.4)], 1.5, (190, 214, 150), 170)
    for k in range(6):
        a = math.radians(k * 60 + 38)
        x, y = c + math.cos(a) * w * 0.19, c + math.sin(a) * w * 0.19
        b.p.poly(b.img, [(c, c), (x - math.sin(a) * 8, y + math.cos(a) * 8), (c + math.cos(a) * w * 0.31, c + math.sin(a) * w * 0.31), (x + math.sin(a) * 8, y - math.cos(a) * 8)], fill=(124, 156, 96, 255), outline=(36, 54, 34, 255), width=1.2)
    b.disc(c, c, 6, ((154, 180, 116), (86, 112, 66)), bev=1)


def generator_unit(b, o, w, h):
    b.corners(o + 8, o + 30, o + w - 8, o + h - 8, inset=10, r=5)
    b.slots(o + w * 0.64, o + h * 0.66, o + w - 28, o + h - 24, 4)
    b.plate(o + w * 0.64, o + 38, o + w - 30, o + 58)
    fx, fy = o + w * 0.34, o + h * 0.58
    for k in range(4):
        a = math.radians(k * 45)
        b.line([(fx - math.cos(a) * 66, fy - math.sin(a) * 66), (fx + math.cos(a) * 66, fy + math.sin(a) * 66)], 3.0, (150, 158, 170), 200)
    b.disc(fx, fy, 14, STEEL, bev=2)
    b.bolt(fx, fy, 5)
    b.line([(o + w * 0.72, o + h * 0.56), (o + w * 0.66, o + 70), (o + w * 0.55, o + 40), (o + w * 0.5, o + 26)], 6.0, INK)
    b.disc(o + 30, o + h - 28, 11, RED, bev=2)
    b.stain(o + 60, o + h - 34, 16, (30, 22, 14), 100)


def safe_box(b, o, w, h):
    c = o + w / 2
    for y in (o + 40, o + h - 40):
        b.box(o + 11, y - 12, o + 24, y + 12, STEEL, r=3, bev=2)  # the hinges
        b.bolt(o + 17.5, y, 3)
    for k in range(3):  # the wheel that draws the bolts
        a = math.radians(k * 120 + 90)
        b.line([(c, c + 6), (c + math.cos(a) * 20, c + 6 + math.sin(a) * 20)], 5.5, STEEL[1])
        b.disc(c + math.cos(a) * 20, c + 6 + math.sin(a) * 20, 5, BRASS, bev=1.2)
    b.disc(c, c + 6, 8, STEEL, bev=1.8)
    b.plate(c - 26, o + h - 30, c + 26, o + h - 16, BRASS)
    b.corners(o, o, o + w, o + h, inset=8, r=3.6)


def counter(b, o, w, h, sink=False):
    for k in range(1, 4):
        b.seam([(o + k * w / 4, o + 16), (o + k * w / 4, o + 30)], 1.6)
    b.box(o + 30, o + 34, o + 104, o + h - 24, ((186, 138, 88), (132, 94, 56)), r=7, bev=2.4, rot=-4)  # a chopping board
    b.line([(o + 46, o + h - 44), (o + 92, o + 52)], 8.5, INK)
    b.line([(o + 60, o + 83), (o + 92, o + 52)], 5.0, STEEL[0])
    b.line([(o + 46, o + h - 44), (o + 60, o + 83)], 5.0, DARK[0])
    b.dot(o + 42, o + 46, 4.5, (40, 28, 18), 220)
    b.mug(o + 138, o + h - 40)
    if sink:
        sx = o + w * 0.55
        for k in range(5):  # the draining board
            b.seam([(sx + 112 + k * 14, o + 38), (sx + 112 + k * 14, o + h - 30)], 1.6)
        b.box(sx + 40, o + h - 24, sx + 60, o + h - 8, STEEL, r=4, bev=2)  # the tap
        for dx in (26, 74):
            b.disc(sx + dx, o + h - 15, 6, STEEL, bev=1.4)
        b.ring(sx + 50, o + 62, 7, 2.6, INK, 220)
    else:
        b.disc(o + w - 86, o + h / 2 + 4, 30, ((216, 218, 214), (150, 154, 160)), bev=2.5)  # a plate
        b.ring(o + w - 86, o + h / 2 + 4, 20, 1.8, (104, 110, 122), 170)
        b.disc(o + 190, o + 48, 16, RED, bev=2.2)  # a tin
        b.disc(o + 190, o + 48, 8, STEEL, bev=1.2)


def bed(b, o, w, h):
    for y in (o + 210, o + 280, o + 350):  # quilting
        b.line([(o + 14, y), (o + w - 14, y)], 1.8, (34, 42, 28), 150)
        b.line([(o + 14, y + 2.4), (o + w - 14, y + 2.4)], 1.2, (164, 176, 132), 110)
    b.line([(o + w / 2, o + 176), (o + w / 2, o + h - 14)], 1.6, (34, 42, 28), 110)
    for pts in ([(o + 40, o + 48), (o + 72, o + 62), (o + 100, o + 58)], [(o + w - 40, o + 86), (o + w - 74, o + 74)], [(o + 24, o + 122), (o + 74, o + 134)]):
        b.line(pts, 2.0, (96, 104, 124), 120)
    b.box(o + 10, o + 150, o + w - 10, o + 176, ((176, 182, 160), (128, 136, 112)), r=6, bev=2)  # the blanket's turned top
    b.plate(o + w - 62, o + h - 38, o + w - 26, o + h - 20)
    b.corners(o, o, o + w, o + h, inset=7, r=3.6)


def server_rack(b, o, w, h):
    for x in (o + 8, o + w - 14):  # the rails and their screws
        b.box(x, o + 24, x + 6, o + h - 10, STEEL, r=2, bev=1)
        for k in range(6):
            b.bolt(x + 3, o + 34 + k * 32, 2.6)
    for k in range(6):
        for j, col in enumerate(((110, 226, 150), (110, 226, 150), (240, 186, 76))):
            if (k + j) % 3:
                b.dot(o + w - 34 - j * 9, o + 51 + k * 26, 2.4, col)
    b.handle(o + 26, o + 22, o + w - 26, o + 28)
    b.plate(o + 24, o + h - 30, o + 70, o + h - 14)
    for k, col in enumerate(((60, 110, 170), (176, 72, 62), (196, 164, 70))):  # a bundle of cable
        b.line([(o + w - 56 + k * 8, o + h - 6), (o + w - 52 + k * 8, o + h - 26), (o + w - 34 + k * 5, o + h - 36)], 3.4, col)


def table_conference(b, o, w, h):
    for x in (o + w * 0.35, o + w * 0.65):  # the cable ports, open
        for k in range(3):
            b.box(x - 11 + k * 8, o + h / 2 - 4, x - 6 + k * 8, o + h / 2 + 4, STEEL, r=1, bev=0.6)
    b.box(o + 110, o + 38, o + 188, o + 94, DARK, r=5, bev=2.4)  # a laptop, shut
    b.disc(o + 149, o + 66, 7, STEEL, bev=1.2)
    for x, y, rot in ((240, 182, -7), (420, 40, 9), (528, 178, -13)):
        b.sheet(o + x, o + y, 44, 56, rot, 4)
    b.pen(o + 292, o + 216, 38, -12)
    b.pen(o + 480, o + 72, 30, 14, (176, 72, 62))
    b.mug(o + 208, o + 62)
    b.mug(o + 566, o + 70, ((176, 92, 76), (110, 52, 42)))
    b.disc(o + w / 2, o + h / 2, 19, DARK, bev=2.4)  # the conference phone
    for k in range(3):
        a = math.radians(k * 120 - 90)
        b.slots(o + w / 2 + math.cos(a) * 11 - 5, o + h / 2 + math.sin(a) * 11 - 4, o + w / 2 + math.cos(a) * 11 + 5, o + h / 2 + math.sin(a) * 11 + 4, 2)
    b.led(o + w / 2, o + h / 2, (110, 214, 140), 2.6)
    for x, y, dx, dy in ((70, 150, 52, 12), (340, 44, 40, -6), (590, 130, 34, 10)):
        b.scratch(o + x, o + y, dx, dy)


# ------------------------------------------------------------------ the stores
def barrel(b, o, w, h):
    c, r = o + w / 2, w / 2
    for k in range(12):  # the rolled rim's rivets
        a = math.radians(k * 30 + 8)
        b.dot(c + math.cos(a) * r * 0.935, c + math.sin(a) * r * 0.935, 2.2, (196, 202, 214), 215)
    b.box(c + r * 0.7, c - 12, c + r * 0.97, c + 12, STEEL, r=3, bev=1.8)  # the clamp's latch
    b.bolt(c + r * 0.835, c, 4)
    for x, y, rr in ((-0.46, -0.3, 0.13), (0.34, 0.5, 0.1), (-0.1, 0.62, 0.07)):
        b.stain(c + x * r, c + y * r, rr * r, (118, 72, 40), 150)
    b.scratch(c - r * 0.5, c + r * 0.34, r * 0.38, r * 0.14, (214, 220, 232), 120)


def plastic_drum(b, o, w, h):
    c, r = o + w / 2, w / 2
    for k in range(10):
        a = math.radians(k * 36 + 14)
        b.dot(c + math.cos(a) * r * 0.93, c + math.sin(a) * r * 0.93, 1.8, (180, 196, 226), 190)
    b.plate(c - r * 0.3, c + r * 0.02, c + r * 0.18, c + r * 0.24)
    b.scratch(c - r * 0.12, c - r * 0.52, r * 0.42, r * 0.1, (206, 222, 250), 120)


def keg(b, o, w, h):
    c, r = o + w / 2, w / 2
    for k in (0, 1):
        b.ring(c, c, r * 0.7, 7.0, (34, 38, 46), 240, 200 + k * 180, 250 + k * 180)  # the hand holds
    for k in range(6):
        a = math.radians(k * 60 + 20)
        b.dot(c + math.cos(a) * r * 0.45, c + math.sin(a) * r * 0.45, 2.4, (80, 86, 98))
    b.bolt(c, c, 5)
    b.scratch(c - r * 0.42, c + r * 0.3, r * 0.34, r * 0.2, (250, 252, 255), 130)


def tire(b, o, w, h):
    c, r = o + w / 2, w / 2
    b.ring(c, c, r * 0.82, 1.8, (130, 134, 146), 150)
    b.ring(c, c, r * 0.76, 4.5, (112, 116, 128), 150, 30, 78)  # the maker's name on the wall
    b.ring(c, c, r * 0.76, 4.5, (112, 116, 128), 150, 214, 250)
    b.line([(c + r * 0.4, c + r * 0.3), (c + r * 0.53, c + r * 0.4)], 5.0, BRASS[0])  # the valve


def gas_cylinder(b, o, w, h):
    c, r = o + w / 2, w / 2
    b.ring(c, c, r * 0.76, 5.5, (210, 176, 76), 235, 20, 160)  # a hazard band painted round the shoulder
    b.ring(c, c, r * 0.88, 1.8, INK, 150)
    b.scratch(c - r * 0.55, c - r * 0.1, r * 0.2, r * 0.34, (232, 236, 246), 140)
    b.stain(c + r * 0.42, c - r * 0.48, r * 0.18, (112, 70, 40), 120)


def wood_crate(b, o, w, h):
    arm, thick = 46, 14
    for x, sx in ((o + 3, 1), (o + w - 3, -1)):  # iron brackets on the corners
        for y, sy in ((o + 3, 1), (o + h - 3, -1)):
            pts = [(x, y), (x + sx * arm, y), (x + sx * arm, y + sy * thick), (x + sx * thick, y + sy * thick), (x + sx * thick, y + sy * arm), (x, y + sy * arm)]
            b.p.poly(b.img, pts, fill=(78, 84, 98, 255), outline=(18, 20, 26, 255), width=2.0)
            b.line([pts[0], pts[1]], 2.0, (170, 180, 200), 150)
            for bx, by in ((arm - 8, thick / 2), (thick / 2, arm - 8), (thick / 2, thick / 2)):
                b.bolt(x + sx * bx, y + sy * by, 3.2)
    b.text(o + w * 0.7, o + h * 0.27, "NS-04", 20, (62, 38, 20))
    for k in range(2):
        x = o + w * 0.22 + k * 20
        b.p.poly(b.img, [(x, o + h * 0.66), (x + 8, o + h * 0.74), (x + 3, o + h * 0.74), (x + 3, o + h * 0.8), (x - 3, o + h * 0.8), (x - 3, o + h * 0.74), (x - 8, o + h * 0.74)], fill=(62, 38, 20, 220))


def cardboard(b, o, w, h):
    b.ring(o + w * 0.2, o + h * 0.26, 13, 2.6, (136, 62, 44), 170)  # a rubber stamp
    b.line([(o + w * 0.2 - 8, o + h * 0.26 + 3), (o + w * 0.2 + 8, o + h * 0.26 - 3)], 2.4, (136, 62, 44), 170)
    for pts in ([(o + 3, o + 3), (o + 18, o + 15)], [(o + w - 3, o + h - 3), (o + w - 22, o + h - 14)]):
        b.line(pts, 1.8, (112, 76, 42), 170)


def pallet(b, o, w, h):
    bh = (h - 6 * 7) / 7
    for i, (x, rr) in enumerate(((0.3, 6), (0.74, 4.5), (0.14, 4), (0.6, 6.5))):
        y = o + (i * 2) % 7 * (bh + 7) + bh / 2
        b.ring(o + w * x, y, rr, 2.2, (84, 54, 30), 200)
        b.dot(o + w * x, y, rr * 0.4, (84, 54, 30), 220)
    b.text(o + w * 0.68, o + (bh + 7) * 5 + bh / 2, "NS", 19, (70, 46, 26))
    b.stain(o + w * 0.4, o + h * 0.62, 20, (40, 28, 16), 110)
    for x, y, dx in ((0.05, 0.2, 26), (0.78, 0.5, 34), (0.42, 0.9, 30)):
        b.scratch(o + w * x, o + h * y, dx, -3, (236, 208, 160), 130)


def pallet_jack(b, o, w, h):
    for fy in (o + 32, o + h - 32):
        b.box(o + w - 34, fy - 8, o + w - 12, fy + 8, DARK, r=6, bev=2)  # the rollers at the tips
        b.line([(o + w - 23, fy - 7), (o + w - 23, fy + 7)], 2.0, STEEL[0], 200)
        b.bolt(o + 130, fy, 4)
        b.bolt(o + w - 56, fy, 4)
    b.hazard = None
    b.p.hazard_band(b.img, (o + 80, o + 14, o + 92, o + h - 14), (196, 164, 60), (34, 32, 30), 9)
    b.disc(o + 83, o + h / 2, 16, STEEL, bev=2.5)  # the pump's piston
    b.disc(o + 83, o + h / 2, 8, DARK, bev=1.4)
    b.bolt(o + 106, o + 20, 4)
    b.bolt(o + 106, o + h - 20, 4)


def black_tote(b, o, w, h):
    b.box(o + w * 0.34, o + h * 0.36, o + w * 0.66, o + h * 0.64, YELLOW, r=3, bev=1.6)
    b.text(o + w / 2, o + h / 2, "NS-17", 19, (36, 32, 24))
    b.corners(o, o, o + w, o + h, inset=20, r=3.4)
    for x in (o + w * 0.2, o + w * 0.8):
        b.box(x - 13, o + h - 17, x + 13, o + h - 4, STEEL, r=3, bev=1.8)  # latches
        b.dot(x, o + h - 10, 2.4, INK)


def metal_cabinet(b, o, w, h):
    for x0 in (o + 2, o + w - 20):
        for y0 in (o + 2, o + h - 20):
            b.box(x0, y0, x0 + 18, y0 + 18, STEEL, r=5, bev=2)  # corner guards
            b.bolt(x0 + 9, y0 + 9, 3.2)
    b.p.hazard_band(b.img, (o + w * 0.28, o + h - 17, o + w * 0.72, o + h - 9), (196, 164, 60), (34, 32, 30), 9)
    for x in (o + w * 0.18, o + w * 0.82):
        b.handle(x - 11, o + h - 8, x + 11, o + h - 3)
    b.plate(o + 26, o + 14, o + 66, o + 30)
    b.stain(o + w - 42, o + h - 36, 13, (108, 68, 40), 100)


def rack(b, o, w, h, units=2):
    for i in range(units + 1):
        ux = o - 6 + i * (w / units)
        for uy in (o - 6, o + h - 10):
            b.bolt(ux + 8.5, uy + 8.5, 3.4)
    for u in range(units):
        x = o + (u + 0.5) * (w / units)
        b.plate(x - 22, o + h - 12, x + 22, o + h - 1, YELLOW if u % 2 == 0 else PAPER)  # shelf tags on the front beam
        for dx in (-70, 70):
            b.bolt(x + dx, o + h - 5.5, 2.8)
            b.bolt(x + dx, o + 5.5, 2.8)


DRESSING = {f.__name__: f for f in (
    desk, chair_office, chair_plain, table_rect, table_round, couch, locker_bank, vending, fridge, filing_cabinet, electrical_cabinet, workbench, bench, bin_round,
    plant, generator_unit, safe_box, counter, bed, server_rack, table_conference, barrel, plastic_drum, keg, tire, gas_cylinder, wood_crate, cardboard, pallet,
    pallet_jack, black_tote, metal_cabinet, rack)}


def dress(props, img, name, o, w, h, **more):
    """Draws a piece's finishing touches over it. `props` is the make_props module (its brushes)."""
    if name in DRESSING:
        DRESSING[name](Brush(props, img), o, w, h, **more)
    return img
