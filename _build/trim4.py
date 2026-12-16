"""Fourth shortening pass on build.js (52 -> 40 pages)."""
s = open('build.js', encoding='utf-8').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:80])
    s = s.replace(a, b)


# problem statement + concepts in one paragraph
rep(r'''  out.push(BP("Problem statement: ", b.desc.replace(/\s*(Error demo|Demo) ->.*$/, "").replace(/\s+/g, " ").trim()));
  if (concepts) out.push(BP("Concepts used: ", concepts.join(", ") + "."));''',
    r'''  const ps = b.desc.replace(/\s*(Error demo|Demo) ->.*$/, "").replace(/\s+/g, " ").trim();
  out.push(P([R("Problem: ", { bold: true }), R(ps + (/[.!?]$/.test(ps) ? " " : ". ")),
    ...(concepts ? [R("Concepts: ", { bold: true }), R(concepts.join(", ") + ".")] : [])], { keepNext: true }));''')

# at most two result tables per block (message tables always kept)
rep(r'''    groups.forEach(g => {
      if (g.msg && g.items.length > 1) {''',
    r'''    let shown = 0;
    groups.forEach(g => {
      if (!(g.msg && g.items.length > 1) && ++shown > (opts.maxOut ?? 2)) return;
      if (g.msg && g.items.length > 1) {''')

# abstract shorter (fits on the acknowledgement page)
rep(r''' The report presents the requirements, business rules, E-R model, relational schema, a data dictionary for every table, functional dependencies with attribute closure, normalization up to BCNF with lossless-join and dependency-preservation analysis, and the complete SQL implementation."),''',
    r''' The report covers requirements, business rules, the E-R model, relational schema, data dictionary, functional dependencies, attribute closure and normalization up to BCNF."),''')
rep(r'''  P("The implementation covers DDL (CREATE, ALTER, DROP), DML (INSERT, UPDATE, DELETE), queries with WHERE, ORDER BY, aggregate functions, GROUP BY and HAVING, all join types, nested queries, set operations and views. Business rules are enforced with 22 procedural SQL use cases built from functions, triggers, stored procedures, cursors, exception handling and transactions. Finally, 18 integrity and validation tests compare the expected and actual behaviour of the database. All outputs shown in the report were produced by actually executing the scripts."),''',
    r'''  P("The implementation covers DDL, DML, all query types, joins, subqueries, set operations and views; 22 procedural use cases (functions, triggers, procedures, cursors, exception handling, transactions) enforce the business rules, and 18 integrity tests compare expected and actual behaviour. All outputs are from real execution."),''')

# 7.4 anomalies in one paragraph
rep(r'''  bullet([R("Multi-valued attribute: ", { bold: true }), R("authors holds more than one value in a cell.")]),
  bullet([R("Redundancy: ", { bold: true }), R("book title, category and reader details are repeated for every visit.")]),
  bullet([R("Update anomaly: ", { bold: true }), R("changing a reader's email requires changing many rows; missing one leaves inconsistent data.")]),
  bullet([R("Insertion anomaly: ", { bold: true }), R("a new book cannot be stored until someone reserves it.")]),
  bullet([R("Deletion anomaly: ", { bold: true }), R("deleting the only reservation of a book also deletes the book's information.")]),''',
    r'''  P([R("Problems: ", { bold: true }), R("authors is multi-valued; title, category and reader details are repeated (redundancy); changing a reader's email needs many rows changed (update anomaly); a new book cannot be stored until someone reserves it (insertion anomaly); deleting a book's only reservation loses the book (deletion anomaly).")]),''')

# 5.6 mapping rules as one compact list without bullets' extra wording is fine; 5.4 design decisions shorter
rep(r'''  bullet([R("Reservation as an entity: ", { bold: true }), R("logically a relationship between Reader, Book and Reading_Desk, but it has its own attributes and life cycle, so it is modelled as an entity linked to the three by 1:M relationships.")]),''',
    r'''  bullet([R("Reservation as an entity: ", { bold: true }), R("logically a Reader–Book–Desk relationship, but with its own attributes and life cycle, so it is an entity linked to the three by 1:M relationships.")]),''')

# conclusion shorter
rep(r'''  P("Functional dependencies were analysed using attribute closure, and the design was normalized from UNF to BCNF through lossless and dependency-preserving decompositions, which was also verified with a query. The implementation demonstrates DDL, DML, queries, all join types, subqueries, set operations and views, while 22 procedural SQL use cases enforce the business rules with functions, triggers, procedures, cursors, exception handling and transactions. All 18 integrity tests behaved exactly as expected. The ER diagram, relational schema, data dictionary and the actual database are consistent with each other."),''',
    r'''  P("The design was normalized to BCNF through lossless, dependency-preserving decompositions. The implementation demonstrates DDL, DML, all query types, joins, subqueries, set operations and views; 22 procedural use cases enforce the business rules, and all 18 integrity tests behaved as expected."),''')

open('build.js', 'w', encoding='utf-8').write(s)
print("trim4 applied")
