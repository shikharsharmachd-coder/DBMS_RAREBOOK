"""Third shortening pass on build.js: 60 -> 40 pages (college limit)."""
s = open('build.js', encoding='utf-8').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:80])
    s = s.replace(a, b)


# ---- compact code blocks and captions
rep(r'''  spacing: { line: 228, before: i === 0 ? 100 : 0, after: i === arr.length - 1 ? 100 : 0 },''',
    r'''  spacing: { line: 216, before: i === 0 ? 60 : 0, after: i === arr.length - 1 ? 60 : 0 },''')
rep(r'''  children: [new TextRun({ text: ln.length ? ln : " ", font: MONO, size: 16 })],''',
    r'''  children: [new TextRun({ text: ln.length ? ln : " ", font: MONO, size: 15 })],''')
rep(r'''  alignment: AlignmentType.CENTER, spacing: { before: 60, after: 200 },''',
    r'''  alignment: AlignmentType.CENTER, spacing: { before: 40, after: 120 },''')
rep(r'''  spacing: { line: 360, after: opts.after ?? 120, before: opts.before ?? 0 },''',
    r'''  spacing: { line: 360, after: opts.after ?? 80, before: opts.before ?? 0 },''')

# ---- outputs: at most 3 rows per result table
rep(r'''        if (rows.length > 5) rows = [...rows.slice(0, 5), o.columns.map((c, i) => i === 0 ? `… ${o.rows.length - 5} more rows` : "")];''',
    r'''        if (rows.length > 3) rows = [...rows.slice(0, 3), o.columns.map((c, i) => i === 0 ? `… ${o.rows.length - 3} more rows` : "")];''')
rep(r'''      out.push(new Paragraph({ keepNext: true, spacing: { before: 80, after: 40 }, alignment: AlignmentType.LEFT,''',
    r'''      out.push(new Paragraph({ keepNext: true, spacing: { before: 40, after: 20 }, alignment: AlignmentType.LEFT,''')

# ---- TOC: single-spaced entries
rep(r'''    paragraphStyles: [hStyle("Heading1", "Heading 1", 32, 0), hStyle("Heading2", "Heading 2", 28, 1)],''',
    r'''    paragraphStyles: [hStyle("Heading1", "Heading 1", 32, 0), hStyle("Heading2", "Heading 2", 28, 1),
      { id: "TOC1", name: "toc 1", basedOn: "Normal", next: "Normal", run: { font: FONT, size: 24, bold: true }, paragraph: { spacing: { line: 240, before: 60, after: 0 } } },
      { id: "TOC2", name: "toc 2", basedOn: "Normal", next: "Normal", run: { font: FONT, size: 22 }, paragraph: { indent: { left: 360 }, spacing: { line: 240, after: 0 } } }],''')

# ---- front matter: acknowledgement and abstract on one page
rep(r'''H1("Abstract", true)''', r'''H1("Abstract")''')
rep(r'''  new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { before: 600, line: 360 }, children: [R("Aditya Sharma (2510992773)")] }),''',
    r'''  new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { before: 120, line: 360 }, children: [R("Aditya Sharma (2510992773)")] }),''')
rep(r'''  P("The project helped us understand how a real-world problem is converted into a database design, starting from the requirements and the E-R diagram, through the relational schema, data dictionary and normalization, and finally into a working MySQL database with queries, views, procedures, functions, triggers and cursors."),
  P("Every member of the team contributed equally to the design, implementation, testing and documentation of this project."),''',
    r'''  P("The project helped us understand how a real-world problem becomes a working MySQL database. Every member of the team contributed equally to the design, implementation, testing and documentation."),''')
rep(r'''  P("Libraries that hold rare books, manuscripts, historic maps and signed first editions cannot treat them like normal library books. These items are never issued to readers; instead, a registered reader must book a supervised reading desk for a particular time slot and study the item inside the reading room. The items also need regular conservation work, and the library must know who viewed which item and when."),
''', r'''  P("Rare books, manuscripts and historic maps are never issued to readers; a registered reader books a supervised reading desk for a time slot and studies the item in the reading room, while the items need regular conservation work."),
''')

# ---- chapter 1: limitations as one paragraph, tools as one paragraph
a = s.index('  H2("1.6 Limitations"),')
b = s.index('// ================================================================== 2. learning outcomes')
s = s[:a] + r'''  H2("1.6 Limitations"),
  P("No front end is developed, as instructed; all operations are done through SQL in MySQL Workbench. Digitised page images, fines, payments and inter-library loans are outside the scope (rare books are never lent out). Login accounts with GRANT/REVOKE and scheduled jobs are not implemented; reports such as membership expiry are run manually by calling the procedures."),
  H2("1.7 Tools and Technologies"),
  P("MySQL Community Server 8.0.46, MySQL Workbench 8.0 (and the MySQL command-line client), SQL (DDL, DML, DQL and MySQL procedural SQL), Chen notation for the E-R diagram, Windows 11."),
];

''' + s[b:]

# ---- chapter 2: skills as one paragraph
rep(r'''  P("Practical skills gained:", { bold: true, keepNext: true }),
  bullet("Analysing a real-world scenario and extracting requirements and business rules."),
  bullet("Designing and documenting a normalized relational database."),
  bullet("Writing, running and debugging SQL scripts in MySQL Workbench."),
  bullet("Translating business rules into constraints, triggers and stored procedures."),
  bullet("Testing a database systematically with valid and invalid data."),''',
    r'''  BP("Practical skills gained: ", "extracting requirements and business rules from a real scenario; designing and documenting a normalized database; writing and debugging SQL in MySQL Workbench; turning business rules into constraints, triggers and procedures; and testing a database with valid and invalid data."),''')

# ---- chapter 3: one combined functional-requirement table instead of prose + six tables
a = s.index('  H2("3.2 Functionality of Each Module"),')
b = s.index('// ================================================================== 4. business rules')
s = s[:a] + r'''  H2("3.2 Functional Requirements"),
  P("The functional requirements of every module and the database object that implements each one:"),
  grid(["FR ID", "Functional requirement", "Implemented by"], modules.flatMap(m => frs[m[0]]), { widths: [900, 5226, 2900], size: 17 }),
  tCaption("Functional requirements of all modules"),
];

''' + s[b:]

# ---- chapter 5: E-R diagram on a portrait page inside the chapter (no landscape section)
rep(r'''  P("The complete E-R diagram is shown on the next page (Figure 1).", { before: 120 }),''',
    r'''  P("The complete E-R diagram is shown in Figure 1.", { before: 60 }),''')
rep(r'''transformation: { width: 830, height: 566 } })] }),''',
    r'''transformation: { width: 602, height: 410 } })] }),''')
rep(r'''      children: [...front, ...ch1, ...ch2, ...ch3, ...ch4, ...ch5a] },
    { properties: { type: SectionType.NEXT_PAGE, page: { size: { ...A4, orientation: PageOrientation.LANDSCAPE }, margin: { top: 1000, bottom: 1000, left: 1000, right: 1000 } } }, footers: { default: footer }, children: ch5er },
    { properties: { ...portrait, type: SectionType.NEXT_PAGE }, footers: { default: footer }, children: [...ch5b, ...ch6, ...ch7, ...ch8, ...ch9, ...ch10, ...ch11] },''',
    r'''      children: [...front, ...ch1, ...ch2, ...ch3, ...ch4, ...ch5a, ...ch5er, ...ch5b, ...ch6, ...ch7, ...ch8, ...ch9, ...ch10, ...ch11] },''')

# ---- chapter 6: table headings as bold sub-headings with the description, smaller grid
rep(r'''  ch6.push(H2(`6.${i + 1} ${t} Table Data Dictionary`));
  ch6.push(P([R("Table name: ", { bold: true }), R(t + ". "), R(desc[t]._)], { keepNext: true }));''',
    r'''  ch6.push(new Paragraph({ keepNext: true, spacing: { before: 120, after: 40, line: 300 }, children: [R(`6.${i + 1} ${t}: `, { bold: true }), R(desc[t]._)] }));''')
rep(r'''{ widths: [1700, 1900, 2226, 1300, 1900], size: 17 }));''',
    r'''{ widths: [1700, 1900, 2226, 1300, 1900], size: 16 }));''')

# ---- chapter 7: shorter 3NF-vs-BCNF example
rep(r''' It is lossless (T1 ∩ T2 = conservator, which is a key of T1), but the FD (book_id, treatment_type) → conservator can no longer be checked inside a single table, so it is not dependency preserving. This shows the classic trade-off: 3NF can always be both lossless and dependency preserving, while BCNF is always lossless but sometimes loses dependency preservation. In our actual design no such dependency exists, so all tables reach BCNF without losing any dependency.''',
    r''' It is lossless (T1 ∩ T2 = conservator, a key of T1) but not dependency preserving, because (book_id, treatment_type) → conservator no longer lies in one table. Our actual design has no such dependency, so every table reaches BCNF without losing any dependency.''')

open('build.js', 'w', encoding='utf-8').write(s)
print("trim3 applied")
