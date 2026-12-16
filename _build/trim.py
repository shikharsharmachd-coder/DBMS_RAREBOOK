"""One-off edit: shorten the report (applied to build.js)."""
s = open('build.js', encoding='utf-8').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


# 1. no forced page break before every chapter
rep(r'const H1 = (t) => new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: true,',
    r'const H1 = (t, brk = false) => new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: brk,')
rep(r'H1("Abstract")', r'H1("Abstract", true)')
rep(r'H1("Table of Contents")', r'H1("Table of Contents", true)')
rep(r'H1("1. Project Overview")', r'H1("1. Project Overview", true)')

# 2. code blocks without blank lines
rep(r'const code = (src) => src.split(/\r?\n/).map(',
    r'const code = (src) => src.split(/\r?\n/).filter(l => l.trim() !== "").map(')

# 3. block(): merge one-line result outputs, cap rows at 8, heading as bold sub-heading
a = s.index('  if (b.outputs.length) {\n    out.push(P([R("Output:"')
b = s.index('  if (extraNote) out.push(BP("Output: ", extraNote));')
s = s[:a] + r'''  if (b.outputs.length) {
    out.push(P([R("Output:", { bold: true })], { keepNext: true, before: 120, after: 60 }));
    const groups = [];
    b.outputs.forEach(o => {
      const isMsg = o.columns.length === 1 && o.rows.length === 1 && /result|rows_affected/.test(o.columns[0]);
      const last = groups[groups.length - 1];
      if (isMsg && last && last.msg) last.items.push(o);
      else groups.push({ msg: isMsg, items: [o] });
    });
    groups.forEach(g => {
      if (g.msg && g.items.length > 1) {
        out.push(grid(["Statement executed", "Result"], g.items.map(o => [short(o.statement, 60), o.rows[0][0]]), { widths: [4300, 4726], size: 16 }));
        out.push(tCaption(`Output of ${b.id} – messages returned by the calls`));
        return;
      }
      const o = g.items[0];
      out.push(new Paragraph({ keepNext: true, spacing: { before: 80, after: 40 }, alignment: AlignmentType.LEFT,
        children: [new TextRun({ text: "mysql> " + short(o.statement, 100), font: MONO, size: 17, bold: true })] }));
      if (o.columns.length) {
        let rows = o.rows;
        if (rows.length > 8) rows = [...rows.slice(0, 8), o.columns.map((c, i) => i === 0 ? `… ${o.rows.length - 8} more rows` : "")];
        out.push(grid(o.columns, rows));
      } else out.push(P("Empty set (0 rows).", { italics: true }));
      out.push(tCaption(`Output of ${b.id} – ${short(o.statement, 70)}`));
    });
  }
''' + s[b:]
rep('function block(heading, b, concepts, extraNote) {\n  const out = [H2(heading)];',
    'function block(heading, b, concepts, extraNote) {\n  const out = [sub(heading)];')

# 4. 8.1 / 8.2: representative statements only
rep(r'''  P("The complete DDL script creates the database and all eleven tables with PRIMARY KEY, FOREIGN KEY, UNIQUE, NOT NULL, CHECK and DEFAULT constraints.", { keepNext: true }),
  ...code(data.schema_sql.trim()),''',
    r'''  P("The script 01_schema.sql creates the database and all eleven tables with PRIMARY KEY, FOREIGN KEY, UNIQUE, NOT NULL, CHECK and DEFAULT constraints. Every table is documented column by column in the data dictionary (Chapter 6); representative statements are shown below.", { keepNext: true }),
  ...code(pick(data.schema_sql, ["DROP DATABASE", "CREATE DATABASE", "CREATE TABLE Book (", "CREATE TABLE Reservation ("])),''')
rep(r'''  P("Meaningful, realistic records were inserted into every table using INSERT statements:", { keepNext: true }),
  ...code(data.data_sql.trim()),
  P("The data in each table after insertion (SELECT * FROM table) is shown below.", { before: 120 }),''',
    r'''  P("Meaningful, realistic records were inserted into every table using 02_sample_data.sql (6 categories, 10 authors, 12 books, 5 staff, 10 preservation records, 8 readers, 5 desks, 10 reservations and 9 visits). Representative INSERT statements:", { keepNext: true }),
  ...code(pick(data.data_sql, ["INSERT INTO Category", "INSERT INTO Reading_Desk"])),
  P("Data in the main tables after insertion:", { before: 120 }),''')
rep(r'''data.samples.forEach(s => {
  const t = s.statement.replace("SELECT * FROM ", "").replace(";", "");''',
    r'''data.samples.filter(s => /FROM (Book|Reader|Reservation)$/.test(s.statement.replace(";", ""))).forEach(s => {
  const t = s.statement.replace("SELECT * FROM ", "").replace(";", "");''')
rep(r'const short = (s, n = 90) =>',
    r'''function pick(src, starts) {
  const stmts = src.split(/;[ \t]*\r?\n/).map(x => x.replace(/^(\s*--[^\n]*\n|\s*\n)*/, "").trim());
  return starts.map(p => { const f = stmts.find(x => x.startsWith(p)); return f ? f + ";" : ""; }).filter(Boolean).join("\n\n");
}
const short = (s, n = 90) =>''')

# 5. chapter 9 use-case headings out of the TOC (summary table lists them)
rep(r'data.usecases.forEach((u, i) => ch9.push(...block(`9.${i + 1} ${u.id}: ${ucTitles[u.id]}`, u, concepts[u.id], triggerNotes[u.id])));',
    r'data.usecases.forEach((u, i) => ch9.push(...block(`${u.id}: ${ucTitles[u.id]}`, u, concepts[u.id], triggerNotes[u.id])));')
rep(r'  H2("9.0 Summary of Use Cases"),', r'  H2("9.1 Summary of Use Cases"),')
rep(r'''  P("In total: 4 functions, 7 triggers, 11 stored procedures (3 using cursors), 2 views, 2 transactions and exception handling in every procedure."),
];''', r'''  P("In total: 4 functions, 7 triggers, 11 stored procedures (3 using cursors), 2 views, 2 transactions and exception handling in every procedure."),
  H2("9.2 Use Case Implementation"),
];''')

# 6. chapter 10: summary table only
i = s.index('  H2("10.2 Test Details"),')
j = s.index('// ================================================================== 11/12')
s = s[:i] + '];\n\n' + s[j:]
rep(r'every valid input was accepted with the expected default values and row counts.`),',
    r'every valid input was accepted with the expected default values and row counts. The exact SQL of every test is in 04_integrity_tests.sql.`),')

open('build.js', 'w', encoding='utf-8').write(s)
print("trim applied")
