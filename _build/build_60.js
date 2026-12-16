const fs = require("fs");
const {
  Document, Packer, Paragraph, TextRun, HeadingLevel, AlignmentType, Table, TableRow, TableCell,
  WidthType, ShadingType, ImageRun, PageBreak, TableOfContents, Footer, PageNumber,
  PageOrientation, BorderStyle, LevelFormat, VerticalAlign, SectionType,
} = require("docx");

const [, , DATA, ERPNG, OUT] = process.argv;
const data = JSON.parse(fs.readFileSync(DATA, "utf8"));
const FONT = "Times New Roman";
const MONO = "Courier New";
const PW = 9026;
let tableNo = 0, figNo = 0;

// ================================================================== helpers
const R = (text, o = {}) => new TextRun({ text, font: FONT, size: o.size || 24, bold: o.bold, italics: o.italics });
const P = (text, opts = {}) => new Paragraph({
  alignment: opts.align || AlignmentType.JUSTIFIED,
  spacing: { line: 360, after: opts.after ?? 120, before: opts.before ?? 0 },
  keepNext: opts.keepNext,
  children: Array.isArray(text) ? text : [R(text, { bold: opts.bold, italics: opts.italics })],
});
const BP = (label, text) => P([R(label, { bold: true }), R(text)]);
const H1 = (t, brk = false) => new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: brk, children: [new TextRun({ text: t, font: FONT })] });
const H2 = (t) => new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun({ text: t, font: FONT })] });
const sub = (t) => new Paragraph({ keepNext: true, spacing: { before: 160, after: 60, line: 360 }, children: [R(t, { bold: true })] });
const bullet = (text, align = AlignmentType.JUSTIFIED) => new Paragraph({
  numbering: { reference: "bullets", level: 0 }, alignment: align, spacing: { line: 360, after: 40 },
  children: Array.isArray(text) ? text : [R(text)],
});
const numbered = (text, ref) => new Paragraph({
  numbering: { reference: ref, level: 0 }, alignment: AlignmentType.JUSTIFIED,
  spacing: { line: 360, after: 40 }, children: Array.isArray(text) ? text : [R(text)],
});
const caption = (text) => new Paragraph({
  alignment: AlignmentType.CENTER, spacing: { before: 60, after: 200 },
  children: [new TextRun({ text, font: FONT, size: 20 })],
});
const tCaption = (text) => caption(`Table ${++tableNo}: ${text}`);
const fCaption = (text) => caption(`Figure ${++figNo}: ${text}`);
const code = (src) => src.split(/\r?\n/).filter(l => l.trim() !== "").map((ln, i, arr) => new Paragraph({
  alignment: AlignmentType.LEFT,
  spacing: { line: 228, before: i === 0 ? 100 : 0, after: i === arr.length - 1 ? 100 : 0 },
  shading: { type: ShadingType.CLEAR, color: "auto", fill: "F3F3F3" },
  children: [new TextRun({ text: ln.length ? ln : " ", font: MONO, size: 16 })],
}));
const formula = (t) => new Paragraph({ alignment: AlignmentType.LEFT, indent: { left: 540 }, spacing: { line: 300, after: 40 },
  children: [new TextRun({ text: t, font: FONT, size: 24, italics: false })] });

const border = { style: BorderStyle.SINGLE, size: 4, color: "808080" };
const borders = { top: border, bottom: border, left: border, right: border };
function grid(columns, rows, opts = {}) {
  const width = opts.width || PW;
  const n = columns.length;
  const size = opts.size || (n > 7 ? 15 : n > 4 ? 17 : 19);
  let widths = opts.widths;
  if (!widths) {
    const w = columns.map((c, i) => Math.min(Math.max(...[c.length, ...rows.map(r => String(r[i] ?? "").length)], 4), 34));
    const tot = w.reduce((a, b) => a + b, 0);
    widths = w.map(x => Math.floor(width * x / tot));
    widths[widths.length - 1] += width - widths.reduce((a, b) => a + b, 0);
  }
  const cell = (txt, i, head) => new TableCell({
    borders, width: { size: widths[i], type: WidthType.DXA },
    shading: head ? { type: ShadingType.CLEAR, color: "auto", fill: "D9E2F3" } : undefined,
    margins: { top: 10, bottom: 10, left: 60, right: 60 }, verticalAlign: VerticalAlign.CENTER,
    children: [new Paragraph({ alignment: AlignmentType.LEFT, spacing: { line: 240 }, keepNext: opts.keep ?? rows.length <= 25,
      children: [new TextRun({ text: String(txt ?? ""), font: FONT, size, bold: head })] })],
  });
  return new Table({
    width: { size: width, type: WidthType.DXA }, columnWidths: widths, alignment: AlignmentType.CENTER,
    rows: [new TableRow({ tableHeader: true, children: columns.map((c, i) => cell(c, i, true)) }),
      ...rows.map(r => new TableRow({ cantSplit: true, children: r.map((v, i) => cell(v, i, false)) }))],
  });
}
function stripDemos(src) {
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
function pick(src, starts) {
  const stmts = src.split(/;[ \t]*\r?\n/).map(x => x.replace(/^(\s*--[^\n]*\n|\s*\n)*/, "").trim());
  return starts.map(p => { const f = stmts.find(x => x.startsWith(p)); return f ? f + ";" : ""; }).filter(Boolean).join("\n\n");
}
const short = (s, n = 90) => { s = s.replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 3) + "..." : s; };

// renders one block (use case or query): statement, concepts, code, outputs
function block(heading, b, concepts, extraNote, opts = {}) {
  const out = [sub(heading)];
  out.push(BP("Problem statement: ", b.desc.replace(/\s*(Error demo|Demo) ->.*$/, "").replace(/\s+/g, " ").trim()));
  if (concepts) out.push(BP("Concepts used: ", concepts.join(", ") + "."));
  out.push(...code(opts.strip ? stripDemos(b.code) : b.code));
  if (b.outputs.length) {
    const groups = [];
    // a query shown twice (before / after) keeps only its last result
    const outs = b.outputs.filter((o, i) => !b.outputs.slice(i + 1).some(x => x.statement === o.statement && !/result/.test(o.columns[0] || "")));
    outs.forEach(o => {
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
        children: [new TextRun({ text: "mysql> " + (opts.strip ? o.statement.replace(/\s+/g, " ") : short(o.statement, 100)), font: MONO, size: 16, bold: true })] }));
      if (o.columns.length) {
        let rows = o.rows;
        if (rows.length > 5) rows = [...rows.slice(0, 5), o.columns.map((c, i) => i === 0 ? `… ${o.rows.length - 5} more rows` : "")];
        out.push(grid(o.columns, rows, { size: o.columns.length > 7 ? 14 : 16 }));
      } else out.push(P("Empty set (0 rows).", { italics: true }));
      out.push(tCaption(`Output of ${b.id} – ${short(o.statement, 70)}`));
    });
  }
  if (extraNote) out.push(BP("Output: ", extraNote));
  return out;
}

// ================================================================== title page
const noB = { style: BorderStyle.NONE, size: 0, color: "FFFFFF" };
const noBorders = { top: noB, bottom: noB, left: noB, right: noB };
const centre = (t, size, o = {}) => new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: o.before || 0, after: o.after || 0 },
  children: [new TextRun({ text: t, font: FONT, size, bold: o.bold, italics: o.italics })] });
const titlePage = [
  centre("Database Management System", 40, { bold: true, before: 600, after: 200 }),
  centre("(24CSE0209)", 28, { after: 100 }),
  centre("Semester-III (Batch-2025)", 28, { after: 900 }),
  centre("Project Report on", 28, { italics: true, after: 120 }),
  centre("Library Rare Book Archive & Reading Desk System", 40, { bold: true, after: 1000 }),
  centre("CHITKARA UNIVERSITY", 36, { bold: true, after: 1100 }),
  new Table({
    width: { size: PW, type: WidthType.DXA }, columnWidths: [4513, 4513],
    borders: { ...noBorders, insideHorizontal: noB, insideVertical: noB },
    rows: [new TableRow({ children: [
      new TableCell({ width: { size: 4513, type: WidthType.DXA }, borders: noBorders, children: [
        new Paragraph({ children: [new TextRun({ text: "Supervised By:", font: FONT, size: 26, bold: true })] }),
        new Paragraph({ spacing: { before: 120 }, children: [new TextRun({ text: "Faculty Name: ____________________", font: FONT, size: 24 })] }),
      ] }),
      new TableCell({ width: { size: 4513, type: WidthType.DXA }, borders: noBorders, children: [
        new Paragraph({ alignment: AlignmentType.RIGHT, children: [new TextRun({ text: "Submitted By:", font: FONT, size: 26, bold: true })] }),
        ...["Aditya Sharma, 2510992773", "Shikhar Sharma, 2510992726", "Arjun Sheoran, 2510993834", "Group: ______"].map(t =>
          new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { before: 100 }, children: [new TextRun({ text: t, font: FONT, size: 24 })] })),
      ] }),
    ] })],
  }),
  centre("Department of Computer Science & Engineering (Artificial Intelligence and Machine Learning)", 24, { bold: true, before: 1400 }),
  centre("Chitkara University Institute of Engineering & Technology, Punjab", 24),
];

// ================================================================== front matter
const front = [
  new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun({ text: "Acknowledgement", font: FONT })] }),
  P("We would like to express our sincere gratitude to our faculty supervisor and the Department of Computer Science & Engineering (Artificial Intelligence and Machine Learning), Chitkara University Institute of Engineering & Technology, for giving us the opportunity to work on this project as a part of the Database Management System (24CSE0209) course."),
  P("The project helped us understand how a real-world problem is converted into a database design, starting from the requirements and the E-R diagram, through the relational schema, data dictionary and normalization, and finally into a working MySQL database with queries, views, procedures, functions, triggers and cursors."),
  P("Every member of the team contributed equally to the design, implementation, testing and documentation of this project."),
  new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { before: 600, line: 360 }, children: [R("Aditya Sharma (2510992773)")] }),
  new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { line: 360 }, children: [R("Shikhar Sharma (2510992726)")] }),
  new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { line: 360 }, children: [R("Arjun Sheoran (2510993834)")] }),
  H1("Abstract", true),
  P("Libraries that hold rare books, manuscripts, historic maps and signed first editions cannot treat them like normal library books. These items are never issued to readers; instead, a registered reader must book a supervised reading desk for a particular time slot and study the item inside the reading room. The items also need regular conservation work, and the library must know who viewed which item and when."),
  P("This project, the Library Rare Book Archive & Reading Desk System, is a relational database implemented using MySQL 8.0 and MySQL Workbench only, without any front end. It maintains rare book records, authors, categories, preservation details, reader registrations, reading-desk reservations and access history in eleven tables. The report presents the requirements, business rules, E-R model, relational schema, a data dictionary for every table, functional dependencies with attribute closure, normalization up to BCNF with lossless-join and dependency-preservation analysis, and the complete SQL implementation."),
  P("The implementation covers DDL (CREATE, ALTER, DROP), DML (INSERT, UPDATE, DELETE), queries with WHERE, ORDER BY, aggregate functions, GROUP BY and HAVING, all join types, nested queries, set operations and views. Business rules are enforced with 22 procedural SQL use cases built from functions, triggers, stored procedures, cursors, exception handling and transactions. Finally, 18 integrity and validation tests compare the expected and actual behaviour of the database. All outputs shown in the report were produced by actually executing the scripts."),
  P([R("Keywords: ", { bold: true }), R("DBMS, MySQL, E-R model, data dictionary, functional dependency, normalization, BCNF, lossless join, SQL, trigger, stored procedure, cursor, data integrity.")]),
  H1("Table of Contents", true),
  new TableOfContents("Table of Contents", { hyperlink: true, headingStyleRange: "1-2" }),
];

// ================================================================== 1. project overview
const ch1 = [
  H1("1. Project Overview", true),
  H2("1.1 Introduction"),
  P("A rare book archive is a special section of a library that preserves books and documents that are old, valuable, unique or historically important, for example palm-leaf manuscripts, books printed before 1501 (incunabula), first editions of famous works, historic atlases and copies signed by the author. Because these items are fragile and irreplaceable, they are never lent out. The Library Rare Book Archive & Reading Desk System is a database that stores all information about such a collection and about the readers who come to study it."),
  H2("1.2 Business Scenario"),
  P("A researcher who wants to study a rare item first registers with the archive by giving an email address, an ID proof and the name of the institution. The reader then reserves a particular book at a particular reading desk for a date and a time slot (Morning, Afternoon or Evening). On the day of the visit the desk supervisor records the time the reader came in and went out. Meanwhile, conservators regularly treat the books (cleaning, re-binding, deacidification and so on); after each treatment they record the new condition and the date of the next check. A book in poor condition is withdrawn from reading until it is repaired."),
  H2("1.3 Problem Statement"),
  P("When this work is done on paper registers, two readers can be given the same desk for the same slot, a fragile book can be handed out while it should be in the conservation lab, preservation checks get forgotten, membership validity is not checked, and there is no reliable record of who handled a valuable item. The problem is to design and implement a relational database in MySQL that maintains rare book records, authors, categories, preservation details, reader registrations, reading-desk reservations and access history, and that enforces these business rules inside the database itself."),
  H2("1.4 Project Objectives"),
  bullet("Identify the entities, attributes, keys and relationships of a rare book archive and draw a complete E-R diagram."),
  bullet("Convert the E-R diagram into a relational schema and prepare a data dictionary for every table."),
  bullet("Identify functional dependencies and normalize the design up to BCNF with lossless, dependency-preserving decompositions."),
  bullet("Implement the database in MySQL with all required constraints and meaningful sample data."),
  bullet("Demonstrate DDL, DML, queries, joins, subqueries, set operations and views on the database."),
  bullet("Enforce business rules using procedural SQL: functions, triggers, procedures, cursors, exception handling and transactions."),
  bullet("Test data integrity with valid and invalid inputs and record expected and actual behaviour."),
  H2("1.5 Project Scope"),
  P("The system covers the catalogue of rare books with categories and authors, preservation (conservation) history, reader registration and membership status, reading desks, reservations by date and slot, the access log of actual visits, management reports and an automatic audit log."),
  H2("1.6 Limitations"),
  bullet("No front end is developed, as instructed; all operations are performed through SQL in MySQL Workbench."),
  bullet("Digitised page images of the books are not stored."),
  bullet("Fines, payments and inter-library loans are not part of the system because rare books are never lent out."),
  bullet("User login accounts and role-based permissions (GRANT/REVOKE) are not implemented."),
  bullet("Scheduled jobs are not used; reports such as membership expiry are run manually by calling the procedures."),
  H2("1.7 Tools and Technologies"),
  grid(["Item", "Details"], [
    ["Database server", "MySQL Community Server 8.0.46"],
    ["Client / IDE", "MySQL Workbench 8.0 (and MySQL command-line client)"],
    ["Language", "SQL – DDL, DML, DQL and MySQL procedural SQL"],
    ["ER diagram notation", "Chen notation"],
    ["Operating system", "Windows 11"],
  ], { widths: [2800, 6226], size: 22 }),
  tCaption("Tools and technologies used"),
];

// ================================================================== 2. learning outcomes
const ch2 = [
  H1("2. Learning Outcomes"),
  P("The following DBMS concepts were studied and practically demonstrated in this project. The last column shows the section of the report where each concept appears."),
  grid(["DBMS concept", "How it is demonstrated", "Section"], [
    ["Conceptual design", "Entities, attributes, keys, relationships, cardinality and participation in a Chen E-R diagram", "5"],
    ["Relational model", "Mapping the E-R diagram to tables, primary and foreign keys", "5"],
    ["Data dictionary", "Column-level documentation of every table", "6"],
    ["Functional dependencies", "Types of FDs, attribute closure, candidate keys", "7"],
    ["Normalization", "UNF → 1NF → 2NF → 3NF → BCNF", "7"],
    ["Decomposition", "Lossless join and dependency preservation", "7, 8.14"],
    ["DDL", "CREATE DATABASE/TABLE, ALTER TABLE, DROP COLUMN/INDEX/TABLE/VIEW", "8"],
    ["Constraints", "PRIMARY KEY, FOREIGN KEY, UNIQUE, NOT NULL, CHECK, DEFAULT, ENUM", "6, 8, 10"],
    ["DML", "INSERT, UPDATE, DELETE", "8"],
    ["Queries", "WHERE, ORDER BY, BETWEEN, IN, LIKE, aggregate functions, GROUP BY, HAVING", "8"],
    ["Joins", "INNER, LEFT, RIGHT and FULL OUTER JOIN equivalent", "8"],
    ["Subqueries", "Single-row, nested, IN/NOT IN, EXISTS, ALL, derived table, correlated", "8, 9"],
    ["Set operations", "UNION, UNION ALL, INTERSECT and MINUS equivalents", "8"],
    ["Views", "Join views, updatable view WITH CHECK OPTION, CREATE OR REPLACE, DROP VIEW", "8, 9"],
    ["Procedural SQL", "Functions, procedures, triggers, cursors, control structures", "9"],
    ["Exception handling", "SIGNAL, DECLARE HANDLER, GET DIAGNOSTICS", "9"],
    ["Transactions", "START TRANSACTION, COMMIT, ROLLBACK", "9"],
    ["Data integrity testing", "18 tests with expected vs actual results", "10"],
  ], { widths: [2200, 5726, 1100], size: 19 }),
  tCaption("DBMS concepts demonstrated in the project"),
  P("Practical skills gained:", { bold: true, keepNext: true }),
  bullet("Analysing a real-world scenario and extracting requirements and business rules."),
  bullet("Designing and documenting a normalized relational database."),
  bullet("Writing, running and debugging SQL scripts in MySQL Workbench."),
  bullet("Translating business rules into constraints, triggers and stored procedures."),
  bullet("Testing a database systematically with valid and invalid data."),
];

// ================================================================== 3. scope & functional requirements
const modules = [
  ["M1", "Catalogue Management", "Stores rare books with category, authors, shelf location, condition, rarity and value; supports search.", "Category, Author, Book, Book_Author"],
  ["M2", "Preservation Management", "Records conservation treatments, updates book condition and tracks next check dates.", "Preservation_Record, Staff, Book"],
  ["M3", "Reader Management", "Registers readers, validates unique email/ID proof and manages membership status.", "Reader"],
  ["M4", "Reservation Management", "Books a desk and a book for a date and slot, checks clashes and rules, allows cancellation.", "Reservation, Reading_Desk"],
  ["M5", "Visit & Access Tracking", "Records time-in and time-out of each visit and completes the reservation.", "Access_Log, Reservation"],
  ["M6", "Reports & Audit", "Produces management reports and keeps an automatic audit trail of changes.", "Views, Audit_Log"],
];
const frs = {
  M1: [["FR-1.1", "Add a rare book with title, category, year, language, unique shelf location, condition, rarity and value.", "Book table, constraints"],
       ["FR-1.2", "Link a book to one or more authors.", "Book_Author"],
       ["FR-1.3", "Show all authors of a book in one line.", "fn_book_authors (UC4)"],
       ["FR-1.4", "Search the catalogue by title, author or category.", "vw_book_catalogue, sp_search_books (UC21)"],
       ["FR-1.5", "Prevent deletion of any rare book record.", "trg_book_before_delete (UC10)"]],
  M2: [["FR-2.1", "Record a treatment with date, type, conservator, condition and next check date.", "sp_return_from_preservation (UC16)"],
       ["FR-2.2", "Update the book's condition and availability automatically after a treatment.", "trg_preservation_after_insert (UC8)"],
       ["FR-2.3", "Send a book to the lab and cancel its future bookings in one step.", "sp_send_for_preservation (UC15)"],
       ["FR-2.4", "List books whose preservation check is overdue or due soon.", "sp_preservation_due_report (UC18)"],
       ["FR-2.5", "Calculate days left until the next check of a book.", "fn_days_to_next_check (UC3)"]],
  M3: [["FR-3.1", "Register a reader with unique email and ID proof.", "sp_register_reader (UC11)"],
       ["FR-3.2", "Store email in lower case and ID proof in upper case.", "trg_reader_before_insert (UC5)"],
       ["FR-3.3", "Change membership status (Active, Suspended, Expired).", "sp_change_reader_status (UC17)"],
       ["FR-3.4", "Expire memberships older than one year.", "sp_expire_memberships (UC19)"],
       ["FR-3.5", "Show visit count and membership level of a reader.", "fn_reader_visit_count, fn_reader_level (UC1, UC2)"]],
  M4: [["FR-4.1", "Reserve a book at a desk for a date and slot after checking all rules.", "sp_make_reservation (UC12)"],
       ["FR-4.2", "Reject reservation of Poor/unavailable books and inactive desks.", "trg_reservation_before_insert (UC6)"],
       ["FR-4.3", "Cancel a booked reservation.", "sp_cancel_reservation (UC13)"],
       ["FR-4.4", "Cancel future bookings when a reader is suspended or expired.", "trg_reader_after_update (UC9)"]],
  M5: [["FR-5.1", "Record time-in and time-out of a visit and mark the reservation Completed in one transaction.", "sp_record_visit (UC14)"],
       ["FR-5.2", "Reject a visit whose time-out is before time-in.", "CHECK chk_log_time, UC14"]],
  M6: [["FR-6.1", "Log every new reservation and status change automatically.", "trg_reservation_after_insert/update (UC7)"],
       ["FR-6.2", "Monthly desk usage report.", "sp_desk_usage_report (UC20)"],
       ["FR-6.3", "Reader activity, most viewed books, collection value and conservator workload reports.", "vw_reader_activity, UC22 queries"]],
};
const ch3 = [
  H1("3. Scope and Functional Requirements"),
  H2("3.1 Major Modules"),
  P("The system is divided into six modules. Each module groups related data and operations."),
  grid(["ID", "Module", "Purpose", "Tables / objects"], modules, { widths: [600, 2100, 4026, 2300], size: 19 }),
  tCaption("Major modules of the system"),
  H2("3.2 Functionality of Each Module"),
  BP("M1 – Catalogue Management. ", "Maintains the master list of rare items. Each book belongs to one category and can have several authors. Its shelf location is unique, and its condition and rarity are restricted to fixed values. A catalogue view joins all this information and a search procedure finds books by title, author or category."),
  BP("M2 – Preservation Management. ", "Every conservation treatment is stored as a separate record so the full history of a book is available. Only a conservator may record a treatment. A trigger copies the new condition to the book and withdraws it from reading if the condition is Poor. A cursor-based report lists overdue checks."),
  BP("M3 – Reader Management. ", "Readers register with a unique email and ID proof. Their membership can be Active, Suspended or Expired. Memberships are valid for one year, and a procedure expires old ones. Functions give the number of visits and a membership level."),
  BP("M4 – Reservation Management. ", "A reservation connects a reader, a book and a desk for a date and time slot. The reservation procedure checks that the reader is active, the date is not in the past, the book is available and in acceptable condition, the desk is active, and that neither the desk nor the book is already booked for that slot."),
  BP("M5 – Visit & Access Tracking. ", "When a reader finishes a visit, the time-in and time-out are stored in the access log and the reservation is marked Completed. Both changes are made in one transaction."),
  BP("M6 – Reports & Audit. ", "Views and queries produce management information, and triggers write every important change into an audit log that cannot be bypassed."),
  H2("3.3 Functional Requirement Tables"),
];
modules.forEach(m => {
  ch3.push(sub(`${m[0]} – ${m[1]}`));
  ch3.push(grid(["FR ID", "Functional requirement", "Implemented by"], frs[m[0]], { widths: [1000, 5026, 3000], size: 19 }));
  ch3.push(tCaption(`Functional requirements of ${m[1]}`));
});

// ================================================================== 4. business rules
const ch4 = [
  H1("4. Business Rules"),
  H2("4.1 Rules and Conditions"),
  P("The following rules describe how the archive works. Each rule is enforced by the database itself, so it cannot be broken by mistake."),
  grid(["Rule ID", "Business rule", "Enforced by"], [
    ["BR-1", "Every book must belong to exactly one existing category.", "NOT NULL + FOREIGN KEY"],
    ["BR-2", "No two books can share the same shelf location.", "UNIQUE"],
    ["BR-3", "Book condition is Excellent, Good, Fair or Poor; rarity is Rare, Very Rare or Unique.", "ENUM"],
    ["BR-4", "The estimated value of a book cannot be negative.", "CHECK"],
    ["BR-5", "Rare book records can never be deleted.", "BEFORE DELETE trigger"],
    ["BR-6", "A reader's email and ID proof must be unique.", "UNIQUE + trigger (case-insensitive)"],
    ["BR-7", "Only Active readers can make reservations.", "sp_make_reservation"],
    ["BR-8", "Reservations cannot be made for a past date.", "sp_make_reservation"],
    ["BR-9", "The same desk or the same book cannot be booked twice for the same date and slot.", "sp_make_reservation"],
    ["BR-10", "Books in Poor condition, books away for preservation and inactive desks cannot be reserved.", "BEFORE INSERT trigger"],
    ["BR-11", "Only a Booked reservation can be cancelled.", "sp_cancel_reservation"],
    ["BR-12", "When a reader is suspended or expired, all future bookings are cancelled.", "AFTER UPDATE trigger"],
    ["BR-13", "A visit's time-out must be after its time-in, on the reservation date.", "CHECK + sp_record_visit"],
    ["BR-14", "Only a Conservator can record a preservation treatment.", "sp_return_from_preservation"],
    ["BR-15", "The next preservation check must be after the treatment date.", "CHECK"],
    ["BR-16", "After a treatment the book's condition is updated; Poor books become unavailable.", "AFTER INSERT trigger"],
    ["BR-17", "Memberships are valid for one year.", "sp_expire_memberships"],
    ["BR-18", "Every reservation and status change is recorded in the audit log.", "AFTER INSERT/UPDATE triggers"],
  ], { widths: [1000, 5226, 2800], size: 19 }),
  tCaption("Business rules of the archive"),
  H2("4.2 Data Validation and Integrity Requirements"),
  grid(["Integrity type", "Requirement", "Applied to"], [
    ["Entity integrity", "Every table has a primary key that is unique and never NULL (AUTO_INCREMENT surrogate keys; composite key in Book_Author).", "All tables"],
    ["Referential integrity", "Every foreign key value must exist in the parent table; a parent row with children cannot be deleted (RESTRICT). Book_Author rows are removed with their parent (CASCADE).", "Book, Book_Author, Preservation_Record, Reservation, Access_Log"],
    ["Domain integrity", "Columns accept only valid data types and allowed values (ENUM for condition, rarity, role, status, slot).", "Book, Staff, Reader, Reservation, Preservation_Record"],
    ["Uniqueness", "No duplicates for category name, shelf location, staff email, reader email, reader ID proof, desk code.", "Category, Book, Staff, Reader, Reading_Desk"],
    ["Mandatory data", "Names, titles, dates, emails and foreign keys are NOT NULL.", "All tables"],
    ["Value checks", "estimated_value ≥ 0; death_year ≥ birth_year; next_check_date > treatment_date; time_out > time_in.", "Book, Author, Preservation_Record, Access_Log"],
    ["Default values", "language = English, condition = Good, rarity = Rare, is_available = TRUE, status = Active / Booked, is_active = TRUE, created_at = current time.", "Book, Reader, Reservation, Reading_Desk"],
    ["Business validation", "Rules that need data from several tables are checked by triggers and stored procedures (BR-5, 7–14, 16–18).", "Triggers and procedures"],
  ], { widths: [1900, 4626, 2500], size: 19 }),
  tCaption("Data validation and integrity requirements"),
];

// ================================================================== 5. ER model & relational schema
const ch5a = [
  H1("5. ER Model and Relational Schema"),
  P("The Entity-Relationship (E-R) model is the conceptual design of the database. It shows the real-world objects (entities), their properties (attributes), the associations between them (relationships) and the number of instances that take part in each association (cardinality)."),
  H2("5.1 Entities and Attributes"),
  grid(["Entity", "Key attribute", "Other attributes"], [
    ["Category", "category_id", "category_name, description"],
    ["Author", "author_id", "author_name, nationality, birth_year, death_year"],
    ["Book", "book_id", "title, publication_year, language, shelf_location, book_condition, rarity_level, estimated_value, is_available"],
    ["Staff", "staff_id", "staff_name, role, email, phone"],
    ["Preservation_Record", "record_id", "treatment_date, treatment_type, condition_after, next_check_date, remarks"],
    ["Reader", "reader_id", "reader_name, email, phone, institution, id_proof_no, reg_date, status"],
    ["Reading_Desk", "desk_id", "desk_code, location, has_magnifier, is_active"],
    ["Reservation", "reservation_id", "res_date, time_slot, status, created_at"],
    ["Access_Log", "log_id", "time_in, time_out, remarks"],
  ], { widths: [2300, 1800, 4926], size: 20 }),
  tCaption("Entities and their attributes"),
  H2("5.2 Primary Keys and Foreign Keys"),
  grid(["Table", "Primary key", "Foreign key(s) → referenced table"], [
    ["Category", "category_id", "—"],
    ["Author", "author_id", "—"],
    ["Book", "book_id", "category_id → Category"],
    ["Book_Author", "(book_id, author_id)", "book_id → Book, author_id → Author"],
    ["Staff", "staff_id", "—"],
    ["Preservation_Record", "record_id", "book_id → Book, staff_id → Staff"],
    ["Reader", "reader_id", "—"],
    ["Reading_Desk", "desk_id", "—"],
    ["Reservation", "reservation_id", "reader_id → Reader, book_id → Book, desk_id → Reading_Desk"],
    ["Access_Log", "log_id", "reservation_id → Reservation, reader_id → Reader, book_id → Book"],
    ["Audit_Log", "audit_id", "— (filled by triggers)"],
  ], { widths: [2300, 2200, 4526], size: 20 }),
  tCaption("Primary and foreign keys"),
  H2("5.3 Relationships and Cardinalities"),
  grid(["Relationship", "Between", "Cardinality", "Meaning"], [
    ["CONTAINS", "Category – Book", "1 : M", "One category has many books; a book belongs to one category."],
    ["WRITTEN_BY", "Book – Author", "M : N", "A book can have many authors and an author can write many books."],
    ["UNDERGOES", "Book – Preservation_Record", "1 : M", "A book can be treated many times; each record is for one book."],
    ["PERFORMS", "Staff – Preservation_Record", "1 : M", "A conservator performs many treatments."],
    ["MAKES", "Reader – Reservation", "1 : M", "A reader can make many reservations."],
    ["RESERVED_IN", "Book – Reservation", "1 : M", "A book appears in many reservations (different slots)."],
    ["ASSIGNED_TO", "Reading_Desk – Reservation", "1 : M", "A desk is used by many reservations (different slots)."],
    ["GENERATES", "Reservation – Access_Log", "1 : 1", "A completed reservation produces one access-log entry."],
  ], { widths: [1600, 2600, 1100, 3726], size: 20 }),
  tCaption("Relationships and cardinalities"),
  P("Participation: every Book must belong to a Category, every Preservation_Record must have a Book and a Staff member, and every Reservation must have a Reader, a Book and a Desk (total participation on the M side). A Book, Reader or Desk may exist without any reservation (partial participation)."),
  H2("5.4 Design Decisions"),
  bullet([R("M:N relationship WRITTEN_BY: ", { bold: true }), R("converted into the associative table Book_Author whose primary key is (book_id, author_id).")]),
  bullet([R("Reservation as an entity: ", { bold: true }), R("logically a relationship between Reader, Book and Reading_Desk, but it has its own attributes and life cycle, so it is modelled as an entity linked to the three by 1:M relationships.")]),
  bullet([R("Derived attributes: ", { bold: true }), R("visit count, membership level and days to next check are not stored; they are calculated by functions, which avoids redundancy.")]),
  bullet([R("Audit_Log: ", { bold: true }), R("a technical table filled only by triggers; it is not part of the business E-R model.")]),
  P("The complete E-R diagram is shown on the next page (Figure 1).", { before: 120 }),
];
const ch5er = [
  H2("5.5 E-R Diagram"),
  new Paragraph({ alignment: AlignmentType.CENTER, children: [new ImageRun({ type: "png", data: fs.readFileSync(ERPNG), transformation: { width: 830, height: 566 } })] }),
  fCaption("E-R diagram of the Library Rare Book Archive & Reading Desk System (Chen notation)"),
];
const relSchema = [
  "Category (category_id, category_name, description)",
  "Author (author_id, author_name, nationality, birth_year, death_year)",
  "Book (book_id, title, category_id→Category, publication_year, language, shelf_location, book_condition, rarity_level, estimated_value, is_available)",
  "Book_Author (book_id→Book, author_id→Author)",
  "Staff (staff_id, staff_name, role, email, phone)",
  "Preservation_Record (record_id, book_id→Book, staff_id→Staff, treatment_date, treatment_type, condition_after, next_check_date, remarks)",
  "Reader (reader_id, reader_name, email, phone, institution, id_proof_no, reg_date, status)",
  "Reading_Desk (desk_id, desk_code, location, has_magnifier, is_active)",
  "Reservation (reservation_id, reader_id→Reader, book_id→Book, desk_id→Reading_Desk, res_date, time_slot, status, created_at)",
  "Access_Log (log_id, reservation_id→Reservation, reader_id→Reader, book_id→Book, time_in, time_out, remarks)",
  "Audit_Log (audit_id, table_name, action, details, action_time)",
];
const ch5b = [
  H2("5.6 Converting the ER Diagram into a Relational Schema"),
  numbered([R("Strong entities: ", { bold: true }), R("each strong entity becomes a table and its key attribute becomes the PRIMARY KEY (integer AUTO_INCREMENT surrogate keys).")], "map"),
  numbered([R("1:M relationships: ", { bold: true }), R("the primary key of the '1' side is added as a FOREIGN KEY in the table on the 'M' side, e.g. CONTAINS adds category_id to Book, MAKES adds reader_id to Reservation.")], "map"),
  numbered([R("M:N relationships: ", { bold: true }), R("a new table holds the primary keys of both sides as foreign keys, together forming a composite primary key: WRITTEN_BY → Book_Author(book_id, author_id).")], "map"),
  numbered([R("1:1 relationships: ", { bold: true }), R("the key of one side is placed as a foreign key on the other side: GENERATES adds reservation_id to Access_Log.")], "map"),
  numbered([R("Multi-valued and derived attributes: ", { bold: true }), R("multiple authors are handled by Book_Author; derived values are computed by functions.")], "map"),
  H2("5.7 Relational Schema"),
  P("Primary key attributes are written first; a foreign key is shown with an arrow to the table it references."),
  ...relSchema.map(s => bullet(s, AlignmentType.LEFT)),
];

// ================================================================== 6. data dictionary
const nameMap = {};
["Category", "Author", "Book", "Book_Author", "Staff", "Preservation_Record", "Reader", "Reading_Desk", "Reservation", "Access_Log", "Audit_Log"].forEach(n => nameMap[n.toLowerCase()] = n);
const tableOrder = Object.values(nameMap);
const colsBy = {}, fkBy = {}, chkBy = {};
data.columns.rows.forEach(r => { const t = nameMap[r[0]]; (colsBy[t] = colsBy[t] || []).push(r); });
data.fks.rows.forEach(r => { const t = nameMap[r[0]]; (fkBy[t] = fkBy[t] || []).push(r); });
data.checks.rows.forEach(r => { const t = nameMap[r[0]]; (chkBy[t] = chkBy[t] || []).push(r); });
const desc = {
  Category: { _: "Stores the type of each rare item.", category_id: "Unique number of the category", category_name: "Name of the category, e.g. Manuscript", description: "Short explanation of the category" },
  Author: { _: "Stores details of the authors of rare books.", author_id: "Unique number of the author", author_name: "Full name of the author", nationality: "Country of the author", birth_year: "Year of birth", death_year: "Year of death (NULL if living or unknown)" },
  Book: { _: "One row for every physical rare book or manuscript.", book_id: "Unique number of the book", title: "Title of the book", category_id: "Category to which the book belongs", publication_year: "Year the book was printed/written", language: "Language of the book", shelf_location: "Exact shelf code in the archive", book_condition: "Physical condition of the book", rarity_level: "How rare the item is", estimated_value: "Insurance value in rupees", is_available: "TRUE if the book can be reserved for reading" },
  Book_Author: { _: "Associative table linking books and authors (M:N).", book_id: "Book written by the author", author_id: "Author of the book" },
  Staff: { _: "Librarians, conservators and desk supervisors.", staff_id: "Unique number of the staff member", staff_name: "Full name", role: "Job role of the staff member", email: "Official email address", phone: "Mobile number" },
  Preservation_Record: { _: "History of conservation treatments done on books.", record_id: "Unique number of the treatment record", book_id: "Book that was treated", staff_id: "Conservator who did the treatment", treatment_date: "Date of the treatment", treatment_type: "Kind of treatment done", condition_after: "Condition of the book after treatment", next_check_date: "Date of the next preservation check", remarks: "Notes by the conservator" },
  Reader: { _: "Researchers registered to use the reading room.", reader_id: "Unique number of the reader", reader_name: "Full name of the reader", email: "Email address (stored in lower case)", phone: "Mobile number", institution: "University or organisation of the reader", id_proof_no: "Government ID proof number (stored in upper case)", reg_date: "Date of registration", status: "Membership status" },
  Reading_Desk: { _: "Desks available in the reading room.", desk_id: "Unique number of the desk", desk_code: "Code painted on the desk, e.g. D-01", location: "Where the desk is placed", has_magnifier: "TRUE if a magnifier is fitted", is_active: "FALSE when the desk is under maintenance" },
  Reservation: { _: "A reader's booking of a book at a desk for a date and slot.", reservation_id: "Unique number of the reservation", reader_id: "Reader who made the booking", book_id: "Book to be studied", desk_id: "Desk assigned", res_date: "Date of the visit", time_slot: "Slot of the day", status: "Current state of the booking", created_at: "Date and time the booking was made" },
  Access_Log: { _: "Record of every actual visit to the reading room.", log_id: "Unique number of the visit", reservation_id: "Reservation for the visit (NULL for walk-in)", reader_id: "Reader who visited", book_id: "Book that was studied", time_in: "Time the reader came in", time_out: "Time the reader left", remarks: "Notes by the desk supervisor" },
  Audit_Log: { _: "Automatic history of changes, written only by triggers.", audit_id: "Unique number of the audit entry", table_name: "Table that was changed", action: "Type of change (INSERT / UPDATE)", details: "Description of the change", action_time: "When the change happened" },
};
const cleanChk = (c) => c.replace(/`/g, "").replace(/\s+/g, " ").replace(/^\((.*)\)$/, "$1").replace(/_utf8mb4/g, "");
const ch6 = [
  H1("6. Data Dictionary"),
  P("A data dictionary describes every column of every table: its data type, constraints, key information and meaning. The data types and constraints below were read from the live MySQL database (INFORMATION_SCHEMA), so they exactly match the implemented tables."),
];
tableOrder.forEach((t, i) => {
  ch6.push(H2(`6.${i + 1} ${t} Table Data Dictionary`));
  ch6.push(P([R("Table name: ", { bold: true }), R(t + ". "), R(desc[t]._)], { keepNext: true }));
  const fks = {}; (fkBy[t] || []).forEach(r => fks[r[1]] = `FK → ${nameMap[r[2]]}(${r[3]})`);
  const rows = colsBy[t].map(r => {
    const [, col, type, nullable, key, def, extra] = r;
    const cons = [];
    if (key === "PRI") cons.push("PRIMARY KEY");
    if (nullable === "NO" && key !== "PRI") cons.push("NOT NULL");
    if (key === "UNI") cons.push("UNIQUE");
    if (extra.includes("auto_increment")) cons.push("AUTO_INCREMENT");
    if (def) cons.push(`DEFAULT ${def}`);
    (chkBy[t] || []).forEach(c => { if (new RegExp("`" + col + "`").test(c[2])) cons.push(`CHECK (${cleanChk(c[2])})`); });
    const keys = [key === "PRI" ? "PK" : "", fks[col] || ""].filter(Boolean).join(", ") || "—";
    return [col, type, cons.join(", ") || "NULL allowed", keys, desc[t][col] || ""];
  });
  ch6.push(grid(["Column name", "Data type", "Constraints", "PK / FK", "Description"], rows, { widths: [1700, 1900, 2226, 1300, 1900], size: 17 }));
  ch6.push(tCaption(`${t} table data dictionary`));
});

// ================================================================== 7. FDs & normalization
const ch7 = [
  H1("7. Functional Dependencies and Normalization"),
  H2("7.1 Functional Dependencies of the Project"),
  P("A functional dependency (FD) X → Y means that if two rows have the same value of X, they must have the same value of Y; in other words, X uniquely determines Y. The FDs identified from the business scenario are:"),
  grid(["FD", "Dependency", "Reason"], [
    ["F1", "category_id → category_name, description", "Each category number identifies one category"],
    ["F2", "category_name → category_id", "Category names are unique"],
    ["F3", "author_id → author_name, nationality, birth_year, death_year", "Each author number identifies one author"],
    ["F4", "book_id → title, category_id, publication_year, language, shelf_location, book_condition, rarity_level, estimated_value, is_available", "Each book number identifies one physical book"],
    ["F5", "shelf_location → book_id", "Only one book stands at a shelf location"],
    ["F6", "staff_id → staff_name, role, email, phone", "Each staff number identifies one person"],
    ["F7", "email (Staff) → staff_id", "Staff emails are unique"],
    ["F8", "record_id → book_id, staff_id, treatment_date, treatment_type, condition_after, next_check_date, remarks", "Each treatment record is unique"],
    ["F9", "reader_id → reader_name, email, phone, institution, id_proof_no, reg_date, status", "Each reader number identifies one reader"],
    ["F10", "email (Reader) → reader_id;  id_proof_no → reader_id", "Email and ID proof are unique"],
    ["F11", "desk_id → desk_code, location, has_magnifier, is_active", "Each desk number identifies one desk"],
    ["F12", "desk_code → desk_id", "Desk codes are unique"],
    ["F13", "reservation_id → reader_id, book_id, desk_id, res_date, time_slot, status, created_at", "Each reservation is unique"],
    ["F14", "log_id → reservation_id, reader_id, book_id, time_in, time_out, remarks", "Each visit is unique"],
  ], { widths: [700, 4826, 3500], size: 18 }),
  tCaption("Functional dependencies identified in the project"),
  H2("7.2 Types of Functional Dependencies"),
  grid(["Type", "Definition", "Example from this project"], [
    ["Trivial FD", "X → Y where Y is a subset of X; always true.", "{book_id, title} → title"],
    ["Non-trivial FD", "X → Y where Y is not a subset of X.", "book_id → title"],
    ["Completely non-trivial", "X → Y where X and Y have no common attribute.", "reader_id → email"],
    ["Full functional dependency", "Y depends on the whole of X and not on any proper subset of X.", "In Book_Author(book_id, author_id, …) nothing depends on only one part — the key is only the pair"],
    ["Partial dependency", "A non-key attribute depends on part of a composite key.", "In BookAuthor(book_id, author_id, author_name): author_id → author_name"],
    ["Transitive dependency", "X → Y and Y → Z, where Y is not a key, so X → Z indirectly.", "reservation_id → reader_id → reader_name"],
    ["Multivalued dependency", "X →→ Y: for one X there is a set of Y values independent of other attributes.", "book_id →→ author_id (a book has a set of authors)"],
  ], { widths: [2000, 3526, 3500], size: 18 }),
  tCaption("Types of functional dependencies with examples"),
  P("Armstrong's axioms used to derive new FDs: Reflexivity (if Y ⊆ X then X → Y), Augmentation (if X → Y then XZ → YZ) and Transitivity (if X → Y and Y → Z then X → Z). From these follow Union, Decomposition and Pseudo-transitivity."),
  H2("7.3 Attribute Closure"),
  P("The closure X⁺ of a set of attributes X is the set of all attributes that X determines. It is computed by starting with X and repeatedly adding the right side of every FD whose left side is already inside the result, until nothing more can be added. Attribute closure is used to test whether X is a super key (X⁺ contains all attributes) and to find candidate keys."),
  P("Consider the single register relation R that a paper system would use:"),
  formula("R (reservation_id, res_date, time_slot, reader_id, reader_name, reader_email, book_id, title, category_id, category_name, desk_id, desk_code, author_id, author_name)"),
  P("with the FDs (taken from Section 7.1 and written for R):", { before: 120 }),
  formula("G1: reservation_id → res_date, time_slot, reader_id, book_id, desk_id"),
  formula("G2: reader_id → reader_name, reader_email          G3: reader_email → reader_id"),
  formula("G4: book_id → title, category_id                   G5: category_id → category_name"),
  formula("G6: desk_id → desk_code                            G7: desk_code → desk_id"),
  formula("G8: author_id → author_name"),
  sub("Example 1: closure of {reservation_id}"),
  grid(["Step", "FD applied", "Result"], [
    ["0", "Start", "{reservation_id}"],
    ["1", "G1", "{reservation_id, res_date, time_slot, reader_id, book_id, desk_id}"],
    ["2", "G2", "+ reader_name, reader_email"],
    ["3", "G4", "+ title, category_id"],
    ["4", "G5", "+ category_name"],
    ["5", "G6", "+ desk_code  (no further change)"],
  ], { widths: [700, 1500, 6826], size: 19 }),
  tCaption("Computing {reservation_id}⁺"),
  P("{reservation_id}⁺ contains every attribute except author_id and author_name, so reservation_id alone is not a key of R."),
  sub("Example 2: closure of {reservation_id, author_id}"),
  P("Adding author_id and applying G8 adds author_name, so {reservation_id, author_id}⁺ = all 14 attributes of R. Neither attribute alone gives all attributes, therefore {reservation_id, author_id} is a candidate key of R."),
  sub("Example 3: closure of {reader_email} and {desk_code}"),
  formula("{reader_email}⁺ = {reader_email, reader_id, reader_name}        (G3, G2)"),
  formula("{desk_code}⁺   = {desk_code, desk_id}                           (G7)"),
  P("These show that reader_email and desk_code are candidate keys of the smaller relations Reader and Reading_Desk, which is why they are declared UNIQUE.", { before: 120 }),
  H2("7.4 Normalization Issues in the Un-normalized Design"),
  P("The paper register below is in un-normalized form (UNF):"),
  grid(["res_no", "res_date", "reader", "reader_email", "book_no", "title", "category", "authors", "desk"], [
    ["1", "2026-10-05", "Aditya Sharma", "aditya.s@…", "1", "Gitanjali (Signed)", "Signed Copy", "Rabindranath Tagore", "D-01"],
    ["6", "2026-11-09", "Shikhar Sharma", "shikhar.s@…", "1", "Gitanjali (Signed)", "Signed Copy", "Rabindranath Tagore", "D-03"],
    ["8", "2026-11-22", "Ananya Das", "ananya.d@…", "9", "Halley Comet Chart", "Map & Atlas", "Edmond Halley, Isaac Newton", "D-02"],
  ], { size: 15 }),
  tCaption("Un-normalized register table"),
  bullet([R("Multi-valued attribute: ", { bold: true }), R("authors holds more than one value in a cell.")]),
  bullet([R("Redundancy: ", { bold: true }), R("book title, category and reader details are repeated for every visit.")]),
  bullet([R("Update anomaly: ", { bold: true }), R("changing a reader's email requires changing many rows; missing one leaves inconsistent data.")]),
  bullet([R("Insertion anomaly: ", { bold: true }), R("a new book cannot be stored until someone reserves it.")]),
  bullet([R("Deletion anomaly: ", { bold: true }), R("deleting the only reservation of a book also deletes the book's information.")]),
  H2("7.5 First Normal Form (1NF)"),
  P("A relation is in 1NF if every attribute holds only atomic values and there are no repeating groups. The multi-valued authors column is removed: each (book, author) pair is stored as a separate row. R is decomposed into:"),
  formula("R1 (reservation_id, res_date, time_slot, reader_id, reader_name, reader_email, book_id, title, category_id, category_name, desk_id, desk_code)"),
  formula("R2 (book_id, author_id, author_name)"),
  P("Key of R1 = reservation_id; key of R2 = (book_id, author_id). Both relations are now in 1NF.", { before: 120 }),
  H2("7.6 Second Normal Form (2NF)"),
  P("A relation is in 2NF if it is in 1NF and no non-key attribute is partially dependent on a composite key. R1 has a single-attribute key, so it is already in 2NF. In R2 the key is (book_id, author_id) but author_id → author_name (G8) is a partial dependency. R2 is decomposed into:"),
  formula("Author (author_id, author_name)          Book_Author (book_id, author_id)"),
  P("Now author_name depends on the whole key of its table, and Book_Author has no non-key attributes, so both are in 2NF.", { before: 120 }),
  H2("7.7 Third Normal Form (3NF)"),
  P("A relation is in 3NF if it is in 2NF and no non-key attribute is transitively dependent on the key. R1 contains the transitive dependencies reservation_id → reader_id → reader_name, reader_email; reservation_id → book_id → title, category_id → category_name; and reservation_id → desk_id → desk_code. R1 is decomposed step by step into:"),
  formula("Reader (reader_id, reader_name, reader_email)"),
  formula("Category (category_id, category_name)"),
  formula("Book (book_id, title, category_id)"),
  formula("Reading_Desk (desk_id, desk_code)"),
  formula("Reservation (reservation_id, res_date, time_slot, reader_id, book_id, desk_id)"),
  P("No table now has a non-key attribute depending on another non-key attribute, so the design is in 3NF. These are exactly the tables of the implemented schema (with their remaining attributes added).", { before: 120 }),
  H2("7.8 Boyce-Codd Normal Form (BCNF)"),
  P("A relation is in BCNF if for every non-trivial FD X → Y, X is a super key. BCNF is stricter than 3NF. Checking every implemented table:"),
  grid(["Table", "Determinants (left sides of FDs)", "All super keys?", "Normal form"], [
    ["Category", "category_id, category_name", "Yes (PK, UNIQUE)", "BCNF"],
    ["Author", "author_id", "Yes", "BCNF"],
    ["Book", "book_id, shelf_location", "Yes (PK, UNIQUE)", "BCNF"],
    ["Book_Author", "(book_id, author_id) only", "Yes", "BCNF"],
    ["Staff", "staff_id, email", "Yes (PK, UNIQUE)", "BCNF"],
    ["Preservation_Record", "record_id", "Yes", "BCNF"],
    ["Reader", "reader_id, email, id_proof_no", "Yes (PK, UNIQUE, UNIQUE)", "BCNF"],
    ["Reading_Desk", "desk_id, desk_code", "Yes (PK, UNIQUE)", "BCNF"],
    ["Reservation", "reservation_id", "Yes", "BCNF"],
    ["Access_Log", "log_id", "Yes", "BCNF*"],
    ["Audit_Log", "audit_id", "Yes", "BCNF"],
  ], { widths: [2100, 3326, 2300, 1300], size: 19 }),
  tCaption("BCNF check of every table"),
  P("* Access_Log also stores reader_id and book_id. They cannot be derived from reservation_id because a supervised walk-in visit is logged with reservation_id = NULL, so no FD reservation_id → reader_id holds in this table and it stays in BCNF."),
  sub("Illustrative example: 3NF but not BCNF"),
  P("Suppose the archive had the rule that each conservator specialises in exactly one treatment type, and a book receives a given treatment type from only one conservator. The relation Treatment_Assignment (book_id, treatment_type, conservator) would have:"),
  formula("(book_id, treatment_type) → conservator          conservator → treatment_type"),
  P("The key is (book_id, treatment_type). The relation is in 3NF because treatment_type is a prime attribute, but it is not in BCNF because conservator is not a super key. The BCNF decomposition is T1 (conservator, treatment_type) and T2 (book_id, conservator). It is lossless (T1 ∩ T2 = conservator, which is a key of T1), but the FD (book_id, treatment_type) → conservator can no longer be checked inside a single table, so it is not dependency preserving. This shows the classic trade-off: 3NF can always be both lossless and dependency preserving, while BCNF is always lossless but sometimes loses dependency preservation. In our actual design no such dependency exists, so all tables reach BCNF without losing any dependency.", { before: 120 }),
  H2("7.9 Decomposition: Lossless Join"),
  P("A decomposition of R into R1 and R2 is lossless if joining R1 and R2 gives back exactly R, with no missing and no extra (spurious) rows. The test is: the decomposition is lossless if R1 ∩ R2 → R1 or R1 ∩ R2 → R2, i.e. the common attributes form a key of at least one of the two relations."),
  grid(["Decomposition step", "Common attributes (R1 ∩ R2)", "Key of", "Lossless?"], [
    ["R → R1, R2 (1NF)", "book_id", "Book part of R1 (book_id → title, category_id); R2 holds the author set (book_id →→ author_id)", "Yes"],
    ["R2 → Author, Book_Author", "author_id", "Author", "Yes"],
    ["R1 → Reader, rest", "reader_id", "Reader", "Yes"],
    ["rest → Book, rest", "book_id", "Book", "Yes"],
    ["Book → Book, Category", "category_id", "Category", "Yes"],
    ["rest → Reading_Desk, Reservation", "desk_id", "Reading_Desk", "Yes"],
  ], { widths: [2700, 2000, 3326, 1000], size: 18 }),
  tCaption("Lossless-join test for each decomposition"),
  P("Practical verification: query Q18 in Section 8.14 joins Reservation with Reader, Book and Reading_Desk and returns exactly the same number of rows as the Reservation table, which confirms that no rows are lost and no spurious rows are created."),
  H2("7.10 Decomposition: Dependency Preservation"),
  P("A decomposition is dependency preserving if every FD of the original relation can be checked inside a single decomposed table, i.e. (F1 ∪ F2 ∪ … ∪ Fn)⁺ = F⁺, where Fi are the FDs that involve only the attributes of table Ri. For our decomposition:"),
  grid(["Original FD", "Checked inside table", "Preserved?"], [
    ["G1: reservation_id → res_date, time_slot, reader_id, book_id, desk_id", "Reservation", "Yes"],
    ["G2: reader_id → reader_name, reader_email", "Reader", "Yes"],
    ["G3: reader_email → reader_id", "Reader", "Yes"],
    ["G4: book_id → title, category_id", "Book", "Yes"],
    ["G5: category_id → category_name", "Category", "Yes"],
    ["G6, G7: desk_id ↔ desk_code", "Reading_Desk", "Yes"],
    ["G8: author_id → author_name", "Author", "Yes"],
  ], { widths: [5026, 2500, 1500], size: 19 }),
  tCaption("Dependency preservation check"),
  P("Every FD lies completely inside one table, so the decomposition is dependency preserving. In MySQL each of these FDs is enforced simply by the PRIMARY KEY or UNIQUE constraint of that table. Hence the final design is in BCNF, lossless and dependency preserving."),
];

// ================================================================== 8. implementation
const qConcepts = {
  Q1: ["CREATE TABLE … AS SELECT", "ALTER TABLE ADD PRIMARY KEY / ADD COLUMN / MODIFY / RENAME COLUMN", "DESCRIBE"],
  Q2: ["ALTER TABLE ADD INDEX", "INFORMATION_SCHEMA"], Q3: ["ALTER TABLE DROP COLUMN", "DROP INDEX", "DROP TABLE"],
  Q4: ["UPDATE with WHERE", "Arithmetic in SET"], Q5: ["DELETE with WHERE", "Subquery in WHERE"],
  Q6: ["WHERE", "ORDER BY ASC/DESC", "BETWEEN", "IN", "LIKE", "AND"], Q7: ["COUNT", "SUM", "AVG", "MIN", "MAX"],
  Q8: ["GROUP BY", "HAVING", "ORDER BY"], Q9: ["INNER JOIN of four tables"], Q10: ["LEFT JOIN", "GROUP BY"],
  Q11: ["RIGHT JOIN", "GROUP BY"], Q12: ["FULL OUTER JOIN equivalent using LEFT JOIN UNION RIGHT JOIN"],
  Q13: ["Single-row subquery", "Nested subquery", "NOT IN", "EXISTS", "ALL", "Derived table"],
  Q14: ["UNION", "UNION ALL"], Q15: ["INTERSECT equivalent with IN", "INTERSECT"], Q16: ["MINUS equivalent with LEFT JOIN … IS NULL", "EXCEPT"],
  Q17: ["CREATE VIEW", "SELECT/INSERT/UPDATE through a view", "WITH CHECK OPTION", "CREATE OR REPLACE VIEW", "DROP VIEW"],
  Q18: ["Lossless-join verification", "Scalar subqueries"],
};
const qSections = [
  ["8.3 Modifying Table Structures (ALTER)", ["Q1", "Q2"]],
  ["8.4 DROP Operations", ["Q3"]],
  ["8.5 UPDATE Operations", ["Q4"]],
  ["8.6 DELETE Operations", ["Q5"]],
  ["8.7 SELECT with WHERE and ORDER BY", ["Q6"]],
  ["8.8 Aggregate Functions", ["Q7"]],
  ["8.9 GROUP BY and HAVING", ["Q8"]],
  ["8.10 Joins", ["Q9", "Q10", "Q11", "Q12"]],
  ["8.11 Nested Queries and Subqueries", ["Q13"]],
  ["8.12 Set Operations: UNION, INTERSECT and MINUS", ["Q14", "Q15", "Q16"]],
  ["8.13 Views", ["Q17"]],
  ["8.14 Lossless-Join Verification", ["Q18"]],
];
const qById = Object.fromEntries(data.queries.map(q => [q.id, q]));
const ch8 = [
  H1("8. Database Implementation"),
  P("The database was implemented in MySQL Workbench using five scripts, run in this order: 01_schema.sql (database and tables), 02_sample_data.sql (sample records), 03_use_cases.sql (procedural SQL, Chapter 9), 04_integrity_tests.sql (Chapter 10) and 05_sql_queries.sql (this chapter). Every output table in this chapter was produced by actually executing the script on MySQL 8.0.46."),
  H2("8.1 Creating the Database and Tables"),
  P("The script 01_schema.sql creates the database and all eleven tables with PRIMARY KEY, FOREIGN KEY, UNIQUE, NOT NULL, CHECK and DEFAULT constraints. Every table is documented column by column in the data dictionary (Chapter 6); representative statements are shown below.", { keepNext: true }),
  ...code(pick(data.schema_sql, ["DROP DATABASE", "CREATE DATABASE", "CREATE TABLE Book (", "CREATE TABLE Reservation ("])),
  H2("8.2 Inserting Sample Records"),
  P("Meaningful, realistic records were inserted into every table using 02_sample_data.sql (6 categories, 10 authors, 12 books, 5 staff, 10 preservation records, 8 readers, 5 desks, 10 reservations and 9 visits). Representative INSERT statements:", { keepNext: true }),
  ...code(pick(data.data_sql, ["INSERT INTO Category", "INSERT INTO Reading_Desk"])),
  P("Data in the Book table after insertion (all tables are populated in the same way):", { before: 120 }),
];
data.samples.filter(s => /FROM (Book)$/.test(s.statement.replace(";", ""))).forEach(s => {
  const t = s.statement.replace("SELECT * FROM ", "").replace(";", "");
  let cols = s.columns, rows = s.rows;
  if (t === "Reader") {
    const keep = ["reader_id", "reader_name", "email", "institution", "id_proof_no", "reg_date", "status"];
    const idx = keep.map(k => cols.indexOf(k)); cols = keep; rows = rows.map(r => idx.map(i => r[i]));
  }
  ch8.push(sub(`Sample data: ${t}`));
  ch8.push(grid(cols, rows));
  ch8.push(tCaption(`Sample data in ${t}`));
});
qSections.forEach(([title, ids]) => {
  ch8.push(new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun({ text: title, font: FONT })] }));
  ids.forEach(id => {
    const b = qById[id];
    const blk = block(`${id}`, b, qConcepts[id], null, { strip: true });
    blk[0] = sub(`${id}: ${b.desc.split(" - ")[0].replace(/\s+/g, " ").split(/[.(]/)[0].trim()}`);
    ch8.push(...blk);
  });
});

// ================================================================== 9. procedural use cases
const concepts = {
  UC1: ["Stored function", "Aggregate function COUNT"], UC2: ["Stored function", "IF-ELSEIF", "Function calling another function"],
  UC3: ["Stored function", "DATEDIFF", "NULL handling"], UC4: ["Stored function", "JOIN on M:N table", "GROUP_CONCAT"],
  UC5: ["BEFORE INSERT trigger", "NEW values", "String functions"], UC6: ["BEFORE INSERT trigger", "SIGNAL (user-defined exception)"],
  UC7: ["AFTER INSERT trigger", "AFTER UPDATE trigger", "OLD / NEW values", "Auditing"], UC8: ["AFTER INSERT trigger", "Trigger updating another table"],
  UC9: ["AFTER UPDATE trigger", "Cascading business rule"], UC10: ["BEFORE DELETE trigger", "SIGNAL"],
  UC11: ["Stored procedure with IN parameters", "EXIT HANDLER for error 1062"],
  UC12: ["Stored procedure", "IF-ELSEIF", "SIGNAL", "EXIT HANDLER FOR SQLEXCEPTION", "GET DIAGNOSTICS"],
  UC13: ["Stored procedure", "CASE statement", "Exception handling"], UC14: ["Transaction (START TRANSACTION, COMMIT, ROLLBACK)", "Exception handling"],
  UC15: ["Transaction", "ROW_COUNT()", "Exception handling"], UC16: ["Stored procedure", "Validation with SIGNAL", "Fires trigger UC8"],
  UC17: ["Stored procedure", "ROW_COUNT()", "Fires trigger UC9"], UC18: ["Cursor", "LOOP and LEAVE", "CASE expression", "Temporary table", "NOT FOUND handler"],
  UC19: ["Cursor", "WHILE loop", "Updating rows in a cursor loop"], UC20: ["Cursor", "Parameterised procedure", "LOOP", "IF-ELSEIF"],
  UC21: ["View", "JOIN", "Functions inside a view", "Search procedure with LIKE"], UC22: ["View", "LEFT JOIN", "GROUP BY / HAVING", "NOT EXISTS", "Correlated subquery"],
};
const ucTitles = {
  UC1: "Count visits of a reader", UC2: "Membership level of a reader", UC3: "Days until next preservation check",
  UC4: "List all authors of a book", UC5: "Clean reader data before insert", UC6: "Block invalid reservations",
  UC7: "Automatic audit of reservations", UC8: "Update book condition after treatment", UC9: "Cancel bookings of suspended reader",
  UC10: "Prevent deletion of rare books", UC11: "Register a new reader", UC12: "Make a desk reservation",
  UC13: "Cancel a reservation", UC14: "Record a completed visit", UC15: "Send a book for preservation",
  UC16: "Return a book from preservation", UC17: "Change membership status", UC18: "Preservation due report",
  UC19: "Expire old memberships", UC20: "Monthly desk usage report", UC21: "Book catalogue and search", UC22: "Management reports",
};
const triggerNotes = {
  UC6: "This trigger acts only when invalid data is inserted. Its error output is shown in Chapter 10 (Tests 16 and 17).",
  UC7: "The rows written by these triggers can be seen in the Audit_Log output of UC12 and in the final audit trail at the end of UC22.",
  UC8: "This trigger fires when sp_return_from_preservation (UC16) inserts a treatment; the output of UC16 shows the book's condition changing to Good and is_available becoming 1.",
  UC9: "This trigger fires when sp_change_reader_status (UC17) suspends a reader; the output of UC17 shows the future booking changing from Booked to Cancelled.",
  UC10: "This trigger acts only when someone tries to delete a book. Its error output is shown in Chapter 10 (Test 18).",
};
const ch9 = [
  H1("9. Procedural SQL Use Cases"),
  P("This chapter presents the use cases that enforce the business rules using procedural SQL. Each use case gives the problem statement, the concepts used, the SQL code (from 03_use_cases.sql) and the actual output. Every stored procedure catches its own errors and returns a readable message, so the script runs from top to bottom without stopping. Demonstration dates are calculated from CURDATE(), so the dates in the outputs depend on the day the script is run."),
  H2("9.1 Summary of Use Cases"),
  grid(["No.", "Use case", "Object created", "Concepts"], data.usecases.map(u => {
    const m = u.code.match(/CREATE (FUNCTION|TRIGGER|PROCEDURE|VIEW) (\w+)/g) || [];
    return [u.id, ucTitles[u.id], m.map(x => x.split(" ")[2]).join(", "), concepts[u.id].slice(0, 3).join(", ")];
  }), { widths: [700, 2500, 2900, 2926], size: 17 }),
  tCaption("Summary of procedural use cases"),
  P("In total: 4 functions, 7 triggers, 11 stored procedures (3 using cursors), 2 views, 2 transactions and exception handling in every procedure."),
  H2("9.2 Use Case Implementation"),
];
data.usecases.forEach((u, i) => ch9.push(...block(`${u.id}: ${ucTitles[u.id]}`, u, concepts[u.id], triggerNotes[u.id], { strip: u.id !== "UC22" })));

// ================================================================== 10. integrity testing
const passCount = data.errors.filter(t => t.result === "Pass").length;
const ch10 = [
  H1("10. Data Integrity and Validation Testing"),
  P("The database was tested with both valid and invalid inputs using 04_integrity_tests.sql. For each test the expected behaviour was written down first; the statement was then executed and the actual behaviour of MySQL was recorded. A test passes when the actual behaviour matches the expected behaviour."),
  H2("10.1 Summary of Test Results"),
  grid(["Test", "Constraint", "Input tested", "Expected", "Actual (MySQL)", "Result"],
    data.errors.map(t => [t.name.replace("Test ", "T"), t.type, t.what, t.expected.replace(/^rejected - /, "Rejected: ").replace(/^accepted - /, "Accepted: "), t.actual.replace(/^ERROR /, "Error "), t.result]),
    { widths: [500, 1150, 2000, 2050, 2626, 700], size: 15, keep: false }),
  tCaption("Expected and actual behaviour for all integrity tests"),
  P(`Result: ${passCount} of ${data.errors.length} tests passed. Every invalid input was rejected by the correct constraint or trigger, and every valid input was accepted with the expected default values and row counts. The exact SQL of every test is in 04_integrity_tests.sql.`),
];

// ================================================================== 11/12
const ch11 = [
  H1("11. Conclusion and Future Scope"),
  H2("11.1 Conclusion"),
  P("The Library Rare Book Archive & Reading Desk System was successfully designed and implemented using MySQL and MySQL Workbench only. From the business scenario, six modules, their functional requirements and eighteen business rules were identified. Nine entities and eight relationships were modelled in an E-R diagram, converted into eleven relational tables and documented in a data dictionary."),
  P("Functional dependencies were analysed using attribute closure, and the design was normalized from UNF to BCNF through lossless and dependency-preserving decompositions, which was also verified with a query. The implementation demonstrates DDL, DML, queries, all join types, subqueries, set operations and views, while 22 procedural SQL use cases enforce the business rules with functions, triggers, procedures, cursors, exception handling and transactions. All 18 integrity tests behaved exactly as expected. The ER diagram, relational schema, data dictionary and the actual database are consistent with each other."),
  H2("11.2 Future Scope"),
  bullet("Scheduled MySQL EVENTs to run membership expiry and preservation reports automatically."),
  bullet("User accounts with GRANT and REVOKE so that only conservators can change preservation data."),
  bullet("Storing digitised page images so readers can study a copy without touching the original."),
  bullet("Reminder notifications for upcoming reservations and overdue preservation checks."),
  H1("12. References"),
  numbered("Silberschatz, A., Korth, H. F., and Sudarshan, S., Database System Concepts, 7th Edition, McGraw-Hill.", "refs"),
  numbered("Elmasri, R. and Navathe, S. B., Fundamentals of Database Systems, 7th Edition, Pearson.", "refs"),
  numbered("Oracle Corporation, MySQL 8.0 Reference Manual, https://dev.mysql.com/doc/refman/8.0/en/", "refs"),
  numbered("Course material, assignment guidelines and rubrics, Database Management System (24CSE0209), Chitkara University.", "refs"),
];

// ================================================================== document
const footer = new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ children: [PageNumber.CURRENT], font: FONT, size: 20 })] })] });
const A4 = { width: 11906, height: 16838 };
const portrait = { page: { size: A4, margin: { top: 1440, bottom: 1440, left: 1440, right: 1440 } } };
const numRef = (ref) => ({ reference: ref, levels: [{ level: 0, format: LevelFormat.DECIMAL, text: "%1.", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 540, hanging: 360 } }, run: { font: FONT } } }] });
const hStyle = (id, name, size, lvl) => ({ id, name, basedOn: "Normal", next: "Normal", quickFormat: true,
  run: { font: FONT, size, bold: true, color: "000000" },
  paragraph: { alignment: AlignmentType.LEFT, spacing: { before: 240, after: lvl ? 120 : 160, line: 360 }, keepNext: true, outlineLevel: lvl } });

const doc = new Document({
  creator: "Aditya Sharma, Shikhar Sharma, Arjun Sheoran",
  title: "Library Rare Book Archive & Reading Desk System",
  styles: {
    default: { document: { run: { font: FONT, size: 24 }, paragraph: { spacing: { line: 360 } } } },
    paragraphStyles: [hStyle("Heading1", "Heading 1", 32, 0), hStyle("Heading2", "Heading 2", 28, 1)],
  },
  numbering: { config: [
    { reference: "bullets", levels: [{ level: 0, format: LevelFormat.BULLET, text: "•", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 540, hanging: 300 } } } }] },
    numRef("map"), numRef("refs"),
  ] },
  sections: [
    { properties: { ...portrait }, children: titlePage },
    { properties: { ...portrait, type: SectionType.NEXT_PAGE, page: { ...portrait.page, pageNumbers: { start: 1 } } }, footers: { default: footer },
      children: [...front, ...ch1, ...ch2, ...ch3, ...ch4, ...ch5a] },
    { properties: { type: SectionType.NEXT_PAGE, page: { size: { ...A4, orientation: PageOrientation.LANDSCAPE }, margin: { top: 1000, bottom: 1000, left: 1000, right: 1000 } } }, footers: { default: footer }, children: ch5er },
    { properties: { ...portrait, type: SectionType.NEXT_PAGE }, footers: { default: footer }, children: [...ch5b, ...ch6, ...ch7, ...ch8, ...ch9, ...ch10, ...ch11] },
  ],
});
Packer.toBuffer(doc).then(buf => { fs.writeFileSync(OUT, buf); console.log("written", buf.length, "bytes; tables", tableNo, "figures", figNo); });
