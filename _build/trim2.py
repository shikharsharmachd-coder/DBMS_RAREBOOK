"""Second shortening pass on build.js."""
s = open('build.js', encoding='utf-8').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:80])
    s = s.replace(a, b)


# smaller, tighter code font
rep(r'''  spacing: { line: 240, before: i === 0 ? 120 : 0, after: i === arr.length - 1 ? 120 : 0 },
  shading: { type: ShadingType.CLEAR, color: "auto", fill: "F3F3F3" },
  children: [new TextRun({ text: ln.length ? ln : " ", font: MONO, size: 17 })],''',
    r'''  spacing: { line: 228, before: i === 0 ? 100 : 0, after: i === arr.length - 1 ? 100 : 0 },
  shading: { type: ShadingType.CLEAR, color: "auto", fill: "F3F3F3" },
  children: [new TextRun({ text: ln.length ? ln : " ", font: MONO, size: 16 })],''')

# helper: remove demo SELECT/CALL statements (they are printed above each output)
rep(r'function pick(src, starts) {',
    r'''function stripDemos(src) {
  const out = []; let inDef = false, buf = [];
  src.split(/\r?\n/).forEach(ln => {
    const t = ln.trim();
    if (/^DELIMITER \$\$/.test(t)) { inDef = true; out.push(ln); return; }
    if (inDef) { out.push(ln); if (/^DELIMITER ;/.test(t)) inDef = false; return; }
    if (/^CREATE VIEW/i.test(t)) { inDef = "view"; }
    if (inDef === "view") { out.push(ln); if (t.endsWith(";")) inDef = false; return; }
    if (t.startsWith("--") || t === "") return;          // demo comments
    buf.push(ln);
    if (t.endsWith(";")) {
      const first = buf[0].trim().toUpperCase();
      if (!first.startsWith("SELECT") && !first.startsWith("CALL")) out.push(...buf);
      buf = [];
    }
  });
  return out.join("\n");
}
function pick(src, starts) {''')

# block(): optional demo stripping, no "SQL code:" / "Output:" labels, 6-row cap, compact output tables
rep(r'''  out.push(P([R("SQL code:", { bold: true })], { keepNext: true, after: 0 }));
  out.push(...code(b.code));''',
    r'''  out.push(...code(opts.strip ? stripDemos(b.code) : b.code));''')
rep(r'''    out.push(P([R("Output:", { bold: true })], { keepNext: true, before: 120, after: 60 }));
    const groups = [];''', r'''    const groups = [];''')
rep(r'''        children: [new TextRun({ text: "mysql> " + short(o.statement, 100), font: MONO, size: 17, bold: true })] }));''',
    r'''        children: [new TextRun({ text: "mysql> " + (opts.strip ? o.statement.replace(/\s+/g, " ") : short(o.statement, 100)), font: MONO, size: 16, bold: true })] }));''')
rep(r'''        if (rows.length > 8) rows = [...rows.slice(0, 8), o.columns.map((c, i) => i === 0 ? `… ${o.rows.length - 8} more rows` : "")];
        out.push(grid(o.columns, rows));''',
    r'''        if (rows.length > 6) rows = [...rows.slice(0, 6), o.columns.map((c, i) => i === 0 ? `… ${o.rows.length - 6} more rows` : "")];
        out.push(grid(o.columns, rows, { size: o.columns.length > 7 ? 14 : 16 }));''')
rep(r'function block(heading, b, concepts, extraNote) {', r'function block(heading, b, concepts, extraNote, opts = {}) {')

# use cases: strip demos except UC22 (its queries are the use case)
rep(r'data.usecases.forEach((u, i) => ch9.push(...block(`${u.id}: ${ucTitles[u.id]}`, u, concepts[u.id], triggerNotes[u.id])));',
    r'data.usecases.forEach((u, i) => ch9.push(...block(`${u.id}: ${ucTitles[u.id]}`, u, concepts[u.id], triggerNotes[u.id], { strip: u.id !== "UC22" })));')

# sample data: Book only
rep(r'data.samples.filter(s => /FROM (Book|Reader|Reservation)$/.test(',
    r'data.samples.filter(s => /FROM (Book)$/.test(')
rep(r'P("Data in the main tables after insertion:", { before: 120 }),',
    r'P("Data in the Book table after insertion (all tables are populated in the same way):", { before: 120 }),')

open('build.js', 'w', encoding='utf-8').write(s)
print("trim2 applied")
