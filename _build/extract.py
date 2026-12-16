"""Run the project SQL and collect code + real outputs into data.json (used by build.js)."""
import json, os, re, subprocess, sys
import xml.etree.ElementTree as ET

PROJ = sys.argv[1]
OUT = sys.argv[2]
MYSQL = r"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
env = dict(os.environ, MYSQL_PWD=os.environ["DB_PASSWORD"])
USER = os.environ["DB_USER"]
NIL = "{http://www.w3.org/2001/XMLSchema-instance}nil"


def run(sql, xml=True, force=False):
    args = [MYSQL, "-u", USER, "--default-character-set=utf8mb4"]
    if xml:
        args.append("--xml")
    if force:
        args.append("--force")
    p = subprocess.run(args, input=sql.encode("utf-8"), capture_output=True, env=env)
    return p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace")


def parse_xml(out):
    sets = []
    for chunk in out.split("<?xml")[1:]:
        root = ET.fromstring("<?xml" + chunk)
        for rs in root.iter("resultset"):
            cols, rows = [], []
            for r in rs.findall("row"):
                vals = []
                for f in r.findall("field"):
                    if not rows:
                        cols.append(f.get("name"))
                    vals.append("NULL" if f.get(NIL) == "true" else (f.text or ""))
                rows.append(vals)
            sets.append({"statement": (rs.get("statement") or "").strip(), "columns": cols, "rows": rows})
    return sets


def read(name):
    with open(os.path.join(PROJ, name), encoding="utf-8") as f:
        return f.read()


def split_blocks(src, idpat):
    lines = src.splitlines()
    blocks, cur, i = [], None, 0
    while i < len(lines):
        ln = lines[i]
        m = re.match(r"^-- (" + idpat + r") : (.*)$", ln)
        if m:
            desc = [m.group(2).strip()]
            i += 1
            while not lines[i].startswith("-- ----"):
                desc.append(lines[i][2:].strip())
                i += 1
            cur = {"id": m.group(1), "desc": " ".join(desc), "code": []}
            blocks.append(cur)
            i += 1
            continue
        if ln.startswith("-- ----") and i + 1 < len(lines) and re.match(r"^-- (" + idpat + ")", lines[i + 1]):
            i += 1
            continue
        if ln.startswith("-- ####") or re.match(r"^--  PART [A-E] :", ln):
            cur = None
            i += 1
            continue
        if cur is not None:
            cur["code"].append(ln)
        i += 1
    for b in blocks:
        b["code"] = "\n".join(b["code"]).strip("\n")
    return blocks


def run_marked(blocks, preamble):
    marked = [preamble]
    for b in blocks:
        marked.append(f"SELECT '{b['id']}' AS uc_marker;")
        marked.append(b["code"])
    o, e = run("\n".join(marked))
    if "ERROR" in e:
        sys.exit("SQL error: " + e)
    current, outs = None, {b["id"]: [] for b in blocks}
    for rs in parse_xml(o):
        if rs["columns"] == ["uc_marker"]:
            current = rs["rows"][0][0]
            continue
        if current:
            outs[current].append(rs)
    for b in blocks:
        b["outputs"] = outs[b["id"]]


def reset():
    for f in ("01_schema.sql", "02_sample_data.sql"):
        o, e = run(read(f), xml=False)
        if "ERROR" in e:
            sys.exit(e)


# ---------- sample data snapshot (fresh data) ----------
reset()
o, _ = run("USE rare_book_archive; " + " ".join(
    f"SELECT * FROM {t};" for t in
    ["Category", "Author", "Book", "Book_Author", "Staff", "Preservation_Record",
     "Reader", "Reading_Desk", "Reservation", "Access_Log"]))
samples = parse_xml(o)

# ---------- 03 use cases ----------
src3 = read("03_use_cases.sql")
ucs = split_blocks(src3, r"UC\d+")
run_marked(ucs, src3[:src3.index("-- #####")])

# ---------- 04 integrity tests (after 03, before 05) ----------
src4 = read("04_integrity_tests.sql")
tests = []
for m in re.finditer(r"-- (Test \d+) \(([^)]*)\): ([^\n]*)\n(.*?;)\n-- Expected: ([^\n]*)", src4, re.S):
    tests.append({"name": m.group(1), "type": m.group(2), "what": m.group(3),
                  "sql": m.group(4).strip(), "expected": m.group(5).strip()})
for t in tests:
    sql = "USE rare_book_archive;\n" + t["sql"]
    last = [x for x in t["sql"].split(";") if x.strip()][-1].strip().upper()
    if not last.startswith("SELECT"):
        sql += "\nSELECT ROW_COUNT() AS rows_affected;"
    o, e = run(sql)
    errs = [ln.strip() for ln in e.splitlines() if ln.startswith("ERROR")]
    if errs:
        t["actual"] = re.sub(r" at line \d+", "", errs[0])
        t["accepted"] = False
    else:
        r = parse_xml(o)[-1]
        if r["columns"] == ["rows_affected"]:
            t["actual"] = f"Query OK, {r['rows'][0][0]} row(s) affected"
        else:
            t["actual"] = "Accepted: " + ", ".join(f"{c} = {v}" for c, v in zip(r["columns"], r["rows"][0]))
        t["accepted"] = True
    t["result"] = "Pass" if t["accepted"] == t["expected"].startswith("accepted") else "FAIL"

# ---------- 05 SQL queries ----------
src5 = read("05_sql_queries.sql")
qs = split_blocks(src5, r"Q\d+")
run_marked(qs, src5[:src5.index("-- ----")])

# ---------- schema info from the live database ----------
o, _ = run("""
SELECT c.TABLE_NAME, c.COLUMN_NAME, c.COLUMN_TYPE, c.IS_NULLABLE, c.COLUMN_KEY,
       IFNULL(c.COLUMN_DEFAULT,'') AS COLUMN_DEFAULT, c.EXTRA
FROM information_schema.COLUMNS c
JOIN information_schema.TABLES t ON t.TABLE_SCHEMA=c.TABLE_SCHEMA AND t.TABLE_NAME=c.TABLE_NAME
WHERE c.TABLE_SCHEMA='rare_book_archive' AND t.TABLE_TYPE='BASE TABLE'
ORDER BY c.TABLE_NAME, c.ORDINAL_POSITION;
SELECT TABLE_NAME, COLUMN_NAME, REFERENCED_TABLE_NAME, REFERENCED_COLUMN_NAME, CONSTRAINT_NAME
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA='rare_book_archive' AND REFERENCED_TABLE_NAME IS NOT NULL;
SELECT tc.TABLE_NAME, cc.CONSTRAINT_NAME, cc.CHECK_CLAUSE
FROM information_schema.TABLE_CONSTRAINTS tc
JOIN information_schema.CHECK_CONSTRAINTS cc
  ON cc.CONSTRAINT_SCHEMA = tc.CONSTRAINT_SCHEMA AND cc.CONSTRAINT_NAME = tc.CONSTRAINT_NAME
WHERE tc.TABLE_SCHEMA='rare_book_archive' AND tc.CONSTRAINT_TYPE='CHECK';
""")
cols_rs, fk_rs, chk_rs = parse_xml(o)

# ---------- leave the database in the normal "after all scripts" state ----------
reset()
for f in ("03_use_cases.sql", "05_sql_queries.sql"):
    run(read(f), xml=False)

json.dump({"usecases": ucs, "queries": qs, "columns": cols_rs, "fks": fk_rs, "checks": chk_rs,
           "samples": samples, "errors": tests,
           "schema_sql": read("01_schema.sql"), "data_sql": read("02_sample_data.sql")},
          open(OUT, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print(len(ucs), "use cases;", len(qs), "queries;", len(tests), "tests")
for t in tests:
    print(t["name"], t["result"], t["actual"][:70])
for b in qs:
    print(b["id"], len(b["outputs"]), b["desc"][:60])
