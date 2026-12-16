"""Draws the ER diagram in crow's-foot notation (tables with data types, PK / FK / UK)
from the live schema stored in data.json.  Output: ER_Diagram.png in the project folder."""
import json
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Circle

data = json.load(open("data.json", encoding="utf-8"))
NAMES = {n.lower(): n for n in ["Category", "Author", "Book", "Book_Author", "Staff", "Preservation_Record",
                                 "Reader", "Reading_Desk", "Reservation", "Access_Log", "Audit_Log"]}
fk_cols = {(NAMES[r[0]], r[1]) for r in data["fks"]["rows"]}
cols = {}
for t, c, typ, nul, key, *_ in data["columns"]["rows"]:
    T = NAMES[t]
    short = typ.split("(")[0]
    if typ == "tinyint(1)":
        short = "boolean"
    tag = []
    if key == "PRI":
        tag.append("PK")
    if (T, c) in fk_cols:
        tag.append("FK")
    if key == "UNI":
        tag.append("UK")
    cols.setdefault(T, []).append((short, c, ",".join(tag)))

# ------------------------------------------------------------------ layout
W, RH, HH = 6.0, 0.46, 0.56          # table width, row height, header height
XA, XB, XC = 0.0, 9.4, 19.0          # three columns of tables
place = {                            # table: (x, y_top)
    "Category": (XA, 1.6), "Preservation_Record": (XA, 4.2), "Staff": (XA, 9.6), "Audit_Log": (XA, 14.4),
    "Book": (XB, 0.0), "Reader": (XB, 6.6), "Access_Log": (XB, 12.0),
    "Author": (XC, 0.0), "Book_Author": (XC, 3.6), "Reservation": (XC, 6.6), "Reading_Desk": (XC, 12.0),
}
COLOURS = {"Category": "#f6c9f2", "Author": "#ffd3b0", "Book": "#c5f0d5", "Book_Author": "#d9d4ff",
           "Staff": "#c4effa", "Preservation_Record": "#ffd0d4", "Reader": "#bff0ea", "Reading_Desk": "#f2f1b4",
           "Reservation": "#cdd8ff", "Access_Log": "#fff1b0", "Audit_Log": "#e2e2e2"}
EDGE = {"Category": "#d36bd0", "Author": "#f08a3c", "Book": "#3cbf73", "Book_Author": "#8a7ff0",
        "Staff": "#3cb6d6", "Preservation_Record": "#ec6f7a", "Reader": "#2fbfac", "Reading_Desk": "#bdb92c",
        "Reservation": "#6b84f0", "Access_Log": "#e3bd2a", "Audit_Log": "#8c8c8c"}

fig, ax = plt.subplots(figsize=(13.5, 11.2), dpi=170)
ax.set_xlim(-1.6, XC + W + 1.6)
ax.set_ylim(19.0, -0.9)
ax.axis("off")


def row_y(t, c):
    """centre y of column c of table t"""
    x, y = place[t]
    i = [r[1] for r in cols[t]].index(c)
    return y + HH + RH * i + RH / 2


for t, (x, y) in place.items():
    ec, fc = EDGE[t], COLOURS[t]
    n = len(cols[t])
    ax.add_patch(Rectangle((x, y), W, HH + n * RH, facecolor="white", edgecolor=ec, lw=1.4, zorder=2))
    ax.add_patch(Rectangle((x, y), W, HH, facecolor=fc, edgecolor=ec, lw=1.4, zorder=3))
    ax.text(x + W / 2, y + HH / 2, t.upper(), ha="center", va="center", fontsize=9, weight="bold", zorder=4)
    for i, (typ, c, tag) in enumerate(cols[t]):
        yy = y + HH + i * RH
        ax.add_patch(Rectangle((x, yy), W, RH, facecolor=fc + "55", edgecolor=ec, lw=0.8, zorder=3))
        ax.plot([x + 1.6, x + 1.6], [yy, yy + RH], color=ec, lw=0.8, zorder=4)
        ax.plot([x + W - 1.05, x + W - 1.05], [yy, yy + RH], color=ec, lw=0.8, zorder=4)
        ax.text(x + 0.1, yy + RH / 2, typ, va="center", fontsize=7.6, zorder=5)
        ax.text(x + 1.7, yy + RH / 2, c, va="center", fontsize=8.2, zorder=5,
                weight="bold" if "PK" in tag else "normal")
        ax.text(x + W - 0.98, yy + RH / 2, tag, va="center", fontsize=7.4, zorder=5, weight="bold",
                color="#b00020" if "PK" in tag else "#1f3c88")


def end_symbol(px, py, d, kind):
    """kind: 'one' (||), 'many' (o<), 'zero_one' (o|)  -- d = +1 line leaves to the right, -1 to the left"""
    k = dict(color="#222", lw=1.1, zorder=6)
    if kind == "one":
        for off in (0.18, 0.30):
            ax.plot([px + d * off] * 2, [py - 0.15, py + 0.15], **k)
    elif kind == "many":
        tip = px + d * 0.34
        for dy in (-0.17, 0, 0.17):
            ax.plot([tip, px], [py, py + dy], **k)
        ax.add_patch(Circle((px + d * 0.47, py), 0.085, facecolor="white", edgecolor="#222", lw=1.1, zorder=7))
    elif kind == "zero_one":
        ax.plot([px + d * 0.22] * 2, [py - 0.15, py + 0.15], **k)
        ax.add_patch(Circle((px + d * 0.42, py), 0.085, facecolor="white", edgecolor="#222", lw=1.1, zorder=7))


def link(parent, pcol, child, ccol, lane, label, pkind="one", ckind="many", label_y=None, label_x=None):
    """orthogonal line from parent.pcol to child.ccol through the vertical lane x"""
    (px, _), (cx, _) = place[parent], place[child]
    py, cy = row_y(parent, pcol), row_y(child, ccol)
    p_edge = px + W if lane > px + W / 2 else px
    c_edge = cx + W if lane > cx + W / 2 else cx
    ax.plot([p_edge, lane, lane, c_edge], [py, py, cy, cy], color="#333", lw=1.1, zorder=1)
    end_symbol(p_edge, py, 1 if lane > p_edge else -1, pkind)
    end_symbol(c_edge, cy, 1 if lane > c_edge else -1, ckind)
    ly = label_y if label_y is not None else (py + cy) / 2
    ax.text(label_x if label_x is not None else lane, ly, label, ha="center", va="center", fontsize=7.6, style="italic", zorder=8,
            bbox=dict(facecolor="white", edgecolor="none", pad=0.6))


# gap between column A and B: x 5.6 .. 9.0 ; between B and C: 14.6 .. 18.0
link("Category", "category_id", "Book", "category_id", 6.6, "categorizes", label_x=6.6, label_y=1.95)
link("Book", "book_id", "Preservation_Record", "book_id", 7.3, "undergoes")
link("Book", "book_id", "Access_Log", "book_id", 8.0, "viewed_in", label_y=11.2)
link("Reader", "reader_id", "Access_Log", "reader_id", 8.7, "visits")
link("Staff", "staff_id", "Preservation_Record", "staff_id", -0.8, "performs")
link("Book", "book_id", "Book_Author", "book_id", 16.0, "written_by", label_y=2.6)
link("Book", "book_id", "Reservation", "book_id", 16.7, "reserved_in", label_y=5.4)
link("Reader", "reader_id", "Reservation", "reader_id", 17.4, "makes", label_y=7.0, label_x=16.05)
link("Reservation", "reservation_id", "Access_Log", "reservation_id", 18.2, "generates",
     pkind="zero_one", ckind="zero_one", label_y=11.4)
link("Author", "author_id", "Book_Author", "author_id", XC + W + 0.8, "writes")
link("Reading_Desk", "desk_id", "Reservation", "desk_id", XC + W + 0.8, "assigned_to")

# legend
lx, ly = XB + 0.2, 16.4
ax.text(lx, ly, "Legend", fontsize=9, weight="bold")
ax.text(lx, ly + 0.5, "PK = primary key    FK = foreign key    UK = unique key", fontsize=8)
for i, (kind, txt) in enumerate([("one", "exactly one"), ("many", "zero or many"), ("zero_one", "zero or one")]):
    yy = ly + 1.0 + i * 0.42
    ax.plot([lx + 0.1, lx + 1.1], [yy, yy], color="#333", lw=1.1)
    end_symbol(lx + 1.1, yy, -1, kind)
    ax.text(lx + 1.4, yy, txt, va="center", fontsize=8)
ax.text(XA, 17.8, "Audit_Log is filled only by triggers (no foreign keys).", fontsize=7.6, style="italic")

plt.savefig("er_raw.png", bbox_inches="tight", pad_inches=0.15, facecolor="white")
from PIL import Image
from PIL import ImageOps
im = Image.open("er_raw.png").convert("RGB")
box = ImageOps.invert(im).getbbox()                      # crop the empty white border
im = im.crop((max(box[0] - 12, 0), max(box[1] - 12, 0), box[2] + 12, box[3] + 12))
im.quantize(64).save("er_new.png", optimize=True)
print("saved", Image.open("er_new.png").size)
