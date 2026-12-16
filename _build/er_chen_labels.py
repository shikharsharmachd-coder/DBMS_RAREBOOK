"""Adds PK tags and FK attributes to the original Chen ER diagram (er_chen_orig.png)
without changing anything else.  Output: er_chen_labeled.png"""
import math
import matplotlib
from PIL import Image, ImageDraw, ImageFont

FONTDIR = matplotlib.get_data_path() + "/fonts/ttf/"
F = ImageFont.truetype(FONTDIR + "DejaVuSans.ttf", 15)
FB = ImageFont.truetype(FONTDIR + "DejaVuSans-Bold.ttf", 13)
FI = ImageFont.truetype(FONTDIR + "DejaVuSans-Oblique.ttf", 14)
RED, BLUE, FKFILL = (160, 20, 40), (40, 70, 160), (219, 233, 255)

im = Image.open("er_chen_orig.png").convert("RGB")
d = ImageDraw.Draw(im)


def pk(cx, cy):
    """red PK tag centred at (cx, cy)"""
    d.rounded_rectangle((cx - 17, cy - 11, cx + 17, cy + 11), radius=5, fill="white", outline=RED, width=2)
    d.text((cx, cy), "PK", font=FB, fill=RED, anchor="mm")


def dashed_ellipse(box, dash=10, gap=6):
    x0, y0, x1, y1 = box
    cx, cy, a, b = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
    d.ellipse(box, fill=FKFILL)
    n = 400
    pts = [(cx + a * math.cos(2 * math.pi * k / n), cy + b * math.sin(2 * math.pi * k / n)) for k in range(n + 1)]
    run, draw_on, seg = 0.0, True, [pts[0]]
    for p, q in zip(pts, pts[1:]):
        run += math.dist(p, q)
        seg.append(q)
        if run >= (dash if draw_on else gap):
            if draw_on:
                d.line(seg, fill=BLUE, width=2)
            draw_on, run, seg = not draw_on, 0.0, [q]
    if draw_on and len(seg) > 1:
        d.line(seg, fill=BLUE, width=2)


def fk(text, cx, cy, w, to):
    """FK attribute oval centred at (cx, cy), joined by a line to point `to` on the entity box"""
    h = 44
    # line from the oval edge (direction of `to`) to the entity
    ang = math.atan2(to[1] - cy, to[0] - cx)
    start = (cx + (w / 2) * math.cos(ang), cy + (h / 2) * math.sin(ang))
    d.line([start, to], fill="black", width=2)
    dashed_ellipse((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2))
    d.text((cx, cy), text, font=F, fill="black", anchor="mm")


# ---- move created_at a little to make room for reader_id (FK) under RESERVATION
d.line([(1015, 925), (1098, 892)], fill="white", width=5)
d.rectangle((878, 916, 1052, 981), fill="white")
d.line([(980, 893), (1063, 872)], fill="black", width=2)
d.ellipse((818, 872, 982, 928), fill=(255, 248, 220), outline="black", width=2)
d.text((900, 900), "created_at", font=F, fill="black", anchor="mm")

# ---- foreign keys (dashed blue ovals)
fk("category_id (FK)", 330, 400, 205, (791, 332))
fk("book_id (FK)", 680, 828, 170, (550, 836))
fk("staff_id (FK)", 690, 893, 170, (550, 880))
fk("book_id (FK)", 1255, 690, 160, (1228, 810))
fk("desk_id (FK)", 1445, 778, 150, (1320, 818))
fk("reader_id (FK)", 985, 975, 170, (1110, 889))
fk("reservation_id (FK)", 1640, 1150, 215, (1560, 1257))
fk("reader_id (FK)", 1738, 1224, 160, (1657, 1266))
fk("book_id (FK)", 1318, 1215, 150, (1420, 1268))

# ---- primary keys (red tags beside the underlined key attributes)
for x, y in [(42, 214), (510, 183), (1588, 153), (88, 697), (787, 739), (1650, 710),
             (40, 1216), (608, 1202), (1311, 1432)]:
    pk(x, y)

# ---- M:N relationship becomes table Book_Author
d.text((1390, 232), "table Book_Author: book_id + author_id (PK, FK)", font=FI, fill=BLUE, anchor="mm")

# ---- legend additions
dashed_ellipse((1826, 1378, 1905, 1414))
d.text((1925, 1396), "Foreign key attribute (FK)", font=F, fill="black", anchor="lm")
pk(1865, 1446)
d.text((1925, 1446), "Primary key (PK)", font=F, fill="black", anchor="lm")

im.quantize(64).save("er_chen_labeled.png", optimize=True)
print("saved", im.size)
