# Viva Guide: Library Rare Book Archive & Reading Desk System

Team: Aditya Sharma (2510992773), Shikhar Sharma (2510992726), Arjun Sheoran (2510993834). Group 3G4
Faculty: Niharika Thakur, Pankaj Kumar. Course: DBMS (24CSE0209)

---

## 1. The project in 30 seconds (say this first)

> "Our project is a database for the **rare book section of a library**: old manuscripts, first editions, signed copies and historic maps.
> These books are **never lent out**. A registered reader has to **book a reading desk for a date and a time slot** and study the book inside the reading room.
> The books also need regular **conservation work** (cleaning, re-binding), and the library must know **who viewed which book and when**.
>
> Done on paper, two readers can get the same desk, a fragile book can be handed out while it is in the repair lab, checks get forgotten, and there is no record of who handled a valuable book.
>
> We built it in **MySQL** with **11 tables**, normalized to **BCNF**, and enforced all the rules **inside the database** using **4 functions, 7 triggers, 11 stored procedures (3 with cursors), 3 views, transactions and exception handling**. We tested it with **18 integrity tests**."

**What problem we solve, in one line:** safe, rule-checked booking of rare books and reading desks, plus a full preservation and visit history.

---

## 2. How to run everything (practise this 2 to 3 times at home)

Open **MySQL Workbench** and click **Local instance** (log in as root). Then for each file: **File → Open SQL Script → pick the file → click the lightning icon (Execute all)**.

| Step | File | What it does | What you will see |
|---|---|---|---|
| 1 | `01_schema.sql` | Drops and recreates database `rare_book_archive` and all 11 tables | `SHOW TABLES` lists 11 tables |
| 2 | `02_sample_data.sql` | Inserts sample data (12 books, 8 readers, 5 desks, ...) | No errors |
| 3 | `03_use_cases.sql` | Creates the 22 use cases (functions, triggers, procedures, cursors, views) and runs a demo of each | Many Result tabs at the bottom |
| 4 | `04_integrity_tests.sql` | 18 tests. **15 are supposed to FAIL** (that proves the constraints work) | Red errors in the Output panel |
| 5 | `05_sql_queries.sql` | Q1–Q18: ALTER, DROP, UPDATE, DELETE, WHERE, GROUP BY, joins, subqueries, UNION/INTERSECT/MINUS, views | Many Result tabs |

**Order matters:** always 01 → 02 → 03 → 04 → 05. To start fresh at any time, run **01** again (it deletes and rebuilds everything), then 02, 03, and so on.

**Important for file 04:** "Execute all" **stops at the first error**, and the first test is meant to fail. So do one of these:
- **Best for viva:** put the cursor on **one test** and press **Ctrl + Enter** (runs only that statement). Show the red error and explain it. Then the next test.
- Or turn on **Query → "Continue on SQL Script Error"** (the toggle button in the toolbar) and run the whole file.

**Other shortcuts:**
- **Ctrl + Shift + Enter** runs all statements (or only the selected ones).
- **Ctrl + Enter** runs only the statement under the cursor.
- If the left panel doesn't show the new tables, right-click **Schemas → Refresh All**.

> Files 03, 04 and 05 start with `SET SQL_SAFE_UPDATES = 0;`. Workbench's "Safe Updates" mode otherwise blocks UPDATE or DELETE statements whose WHERE clause doesn't use a key column (Error 1175). If sir asks, that's why that line is there.

---

## 3. Live demo (5 minutes: run 01, 02, 03 first, then type these)

```sql
USE rare_book_archive;

-- 1. All tables
SHOW TABLES;

-- 2. VIEW + FUNCTION: catalogue with authors joined from the M:N table
SELECT * FROM vw_book_catalogue;
SELECT fn_book_authors(9);                       -- Halley Comet Chart -> Edmond Halley, Isaac Newton

-- 3. FUNCTIONS: visit count and membership level (IF-ELSEIF)
SELECT reader_name, fn_reader_visit_count(reader_id) AS visits,
       fn_reader_level(reader_id) AS level FROM Reader;

-- 4. PROCEDURE with business rules (success, then failures)
CALL sp_make_reservation(1, 6, 2, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Evening');   -- confirmed
CALL sp_make_reservation(3, 9, 2, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Evening');   -- desk already booked
CALL sp_make_reservation(1, 4, 3, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Morning');   -- book 4 is in Poor condition
CALL sp_make_reservation(6, 1, 3, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 'Morning');   -- reader's membership expired

-- 5. TRIGGER: the audit log was filled automatically by the booking above
SELECT * FROM Audit_Log ORDER BY audit_id DESC LIMIT 3;

-- 6. TRIGGER: a rare book can never be deleted
DELETE FROM Book WHERE book_id = 1;              -- Error 1644: Rare book records cannot be deleted

-- 7. CURSOR: preservation report (OVERDUE / DUE SOON / OK / NEVER CHECKED)
CALL sp_preservation_due_report();

-- 8. CONSTRAINT: CHECK rejects wrong data
INSERT INTO Book (title, category_id, shelf_location, estimated_value)
VALUES ('Cheap Book', 1, 'RB-Z98', -500);        -- Error 3819: check constraint violated
```

After the demo, re-run 01 → 05 if you want the database back to the clean state shown in the report.

---

## 4. The ER diagram: how to explain it

There are two diagrams on report page 9. Figure 1 is **Chen notation** (the one you submitted). Figure 2 is **crow's-foot notation** (tables with data types).

**Chen symbols:** rectangle = entity, oval = attribute, diamond = relationship, underlined attribute + **PK** tag = primary key, dashed blue oval = **foreign key (FK)**, and 1 / N / M on the lines = cardinality.

**Entities (9) and their primary keys:**
Category (category_id), Author (author_id), Book (book_id), Staff (staff_id), Preservation_Record (record_id), Reader (reader_id), Reading_Desk (desk_id), Reservation (reservation_id), Access_Log (log_id).
Plus **Audit_Log** (audit_id). It's a technical table filled only by triggers, so it has no relationships.

**Relationships, cardinality and the FK that implements each:**

| Relationship | Between | Cardinality | Foreign key |
|---|---|---|---|
| CONTAINS | Category – Book | 1 : N | Book.category_id |
| WRITTEN_BY | Book – Author | **M : N** | new table **Book_Author(book_id, author_id)**: both PK and FK |
| UNDERGOES | Book – Preservation_Record | 1 : N | Preservation_Record.book_id |
| PERFORMS | Staff – Preservation_Record | 1 : N | Preservation_Record.staff_id |
| MAKES | Reader – Reservation | 1 : N | Reservation.reader_id |
| RESERVED_IN | Book – Reservation | 1 : N | Reservation.book_id |
| ASSIGNED_TO | Reading_Desk – Reservation | 1 : N | Reservation.desk_id |
| GENERATES | Reservation – Access_Log | 1 : 1 | Access_Log.reservation_id |

**Design questions sir may ask:**
- **Why is Reservation an entity and not just a relationship?** It connects Reader, Book and Desk (a ternary relationship), and it has its own attributes (date, slot, status) and life cycle (Booked → Completed / Cancelled). So we made it an entity.
- **How did you convert M:N?** By creating a junction table Book_Author. Its primary key is the pair (book_id, author_id), and each column is also a foreign key. Example: *Halley Comet Chart* has two authors.
- **Why does Access_Log have reader_id and book_id when reservation_id already gives them?** Because a supervised walk-in visit is logged with `reservation_id = NULL`. That's why reservation_id is nullable.
- **Why aren't visit count and membership level stored?** They are **derived attributes**. We calculate them with functions, so they can never become out of date (no redundancy).
- **Participation:** total on the many side (every Book must have a Category; every Reservation must have a Reader, a Book and a Desk). Partial on the other side (a Reader may have no reservations).

---

## 5. The 11 tables in one line each

| Table | Stores | Key constraints to mention |
|---|---|---|
| Category | type of item (Manuscript, First Edition, ...) | category_name UNIQUE |
| Author | author details | CHECK death_year ≥ birth_year |
| Book | each physical rare book | shelf_location UNIQUE, ENUM condition/rarity, CHECK value ≥ 0, DEFAULT is_available TRUE |
| Book_Author | which author wrote which book (M:N) | composite PK, ON DELETE CASCADE |
| Staff | librarians, conservators, desk supervisors | role ENUM, email UNIQUE |
| Preservation_Record | every conservation treatment | CHECK next_check_date > treatment_date |
| Reader | registered researchers | email and id_proof_no UNIQUE, status ENUM (Active/Suspended/Expired) |
| Reading_Desk | desks in the reading room | desk_code UNIQUE, is_active (D-05 under maintenance) |
| Reservation | reader + book + desk + date + slot | slot ENUM (Morning/Afternoon/Evening), status ENUM |
| Access_Log | actual visits (time in/out) | CHECK time_out > time_in |
| Audit_Log | automatic history of changes | written only by triggers |

---

## 6. Normalization (Chapter 7 of the report)

Start from a single paper "register" table holding reservation, reader, book, category, desk and author details all together.

- **Problems (anomalies):** the authors column has many values in one cell; reader and book details repeat on every row. **Update anomaly:** change an email in many rows. **Insertion anomaly:** can't add a book until someone reserves it. **Deletion anomaly:** deleting the only reservation loses the book.
- **1NF:** atomic values, no repeating groups. Move authors to separate rows: (book_id, author_id, author_name).
- **2NF:** no **partial dependency** on part of a composite key. author_name depends only on author_id, so split into Author and Book_Author.
- **3NF:** no **transitive dependency**. reservation_id → reader_id → reader_name, so split into Reader, Book, Category, Reading_Desk and Reservation.
- **BCNF:** for every FD X → Y, X must be a super key. Every determinant in our tables is a PK or UNIQUE (e.g. Reader: reader_id, email and id_proof_no are all candidate keys). So every table is in BCNF.
- **Attribute closure example:** {reservation_id}⁺ gives every attribute except author_id and author_name, so reservation_id alone is not a key of the big table. {reservation_id, author_id}⁺ gives all attributes, so that pair is a candidate key.
- **Lossless join:** the common attribute of each split is a key of one side (e.g. reader_id is the key of Reader). Proved by **Q18**: the join returns the same 14 rows as the Reservation table.
- **Dependency preservation:** every FD lies completely inside one table, enforced by its PK or UNIQUE constraint.

---

## 7. The 22 use cases (file 03): what each one shows

**Functions (UC1–UC4)**
- **UC1** `fn_reader_visit_count`: number of visits (COUNT).
- **UC2** `fn_reader_level`: Gold (3+ visits), Silver (1–2), New (0), using IF-ELSEIF; it calls UC1.
- **UC3** `fn_days_to_next_check`: days until the next preservation check (DATEDIFF; negative = overdue).
- **UC4** `fn_book_authors`: all authors of a book in one string (JOIN on the M:N table + GROUP_CONCAT).

**Triggers (UC5–UC10)**
- **UC5** `trg_reader_before_insert`: stores email in lower case and ID proof in upper case (BEFORE INSERT, changes NEW values).
- **UC6** `trg_reservation_before_insert`: blocks Poor or unavailable books and inactive desks (SIGNAL raises an error).
- **UC7** `trg_reservation_after_insert / after_update`: automatic audit trail in Audit_Log (uses OLD and NEW).
- **UC8** `trg_preservation_after_insert`: after a treatment, updates the book's condition; a Poor book becomes unavailable.
- **UC9** `trg_reader_after_update`: if a reader is Suspended or Expired, all their future bookings are cancelled.
- **UC10** `trg_book_before_delete`: rare books can never be deleted.

**Procedures, exception handling, transactions (UC11–UC17)**
- **UC11** `sp_register_reader`: EXIT HANDLER FOR 1062 (duplicate email) returns a friendly message.
- **UC12** `sp_make_reservation`: checks 7 rules (active reader, future date, book available, desk active, desk free, book free, ...), uses SIGNAL and GET DIAGNOSTICS.
- **UC13** `sp_cancel_reservation`: CASE statement; only a Booked reservation can be cancelled.
- **UC14** `sp_record_visit`: **TRANSACTION**. It inserts into Access_Log and marks the reservation Completed; both happen or neither does (ROLLBACK on error).
- **UC15** `sp_send_for_preservation`: transaction. It marks the book unavailable and cancels its future bookings; ROW_COUNT() reports how many were cancelled.
- **UC16** `sp_return_from_preservation`: only a Conservator may record a treatment; this fires UC8.
- **UC17** `sp_change_reader_status`: changes membership status; this fires UC9.

**Cursors (UC18–UC20)**
- **UC18** `sp_preservation_due_report`: cursor + LOOP + CASE labels each book OVERDUE / DUE SOON / OK / NEVER CHECKED into a temporary table.
- **UC19** `sp_expire_memberships`: cursor + WHILE loop expires memberships older than 1 year.
- **UC20** `sp_desk_usage_report(month, year)`: parameterised monthly desk-usage report.

**Views and reports (UC21–UC22)**
- **UC21** `vw_book_catalogue` + `sp_search_books('Tagore')`: catalogue view and search with LIKE.
- **UC22** `vw_reader_activity` + reports using LEFT JOIN, GROUP BY / HAVING, NOT EXISTS and a correlated subquery.

---

## 8. The 18 queries (file 05)

| Q | Topic | One-line meaning |
|---|---|---|
| Q1 | CREATE TABLE AS SELECT + ALTER (ADD PK, ADD/MODIFY/RENAME COLUMN) | archive table of expired readers |
| Q2 | ALTER TABLE ADD INDEX | index on Book title for faster search |
| Q3 | DROP COLUMN / DROP INDEX / DROP TABLE | clean up the archive table |
| Q4 | UPDATE | change a phone number; raise Unique books' value by 5% |
| Q5 | DELETE (with subquery) | remove old cancelled bookings; delete a reader with no bookings |
| Q6 | WHERE, ORDER BY, BETWEEN, IN, LIKE | filtered and sorted lists |
| Q7 | COUNT, SUM, AVG, MIN, MAX | collection statistics |
| Q8 | GROUP BY + HAVING | categories / readers above a limit |
| Q9 | INNER JOIN (4 tables) | full reservation details |
| Q10 | LEFT JOIN | every book with its treatment count (even 0) |
| Q11 | RIGHT JOIN | every desk with its reservation count |
| Q12 | FULL OUTER JOIN = LEFT JOIN UNION RIGHT JOIN | MySQL has no FULL OUTER JOIN |
| Q13 | subqueries: single-row, nested, NOT IN, EXISTS, ALL, derived table | |
| Q14 | UNION / UNION ALL | one contact list of readers + staff |
| Q15 | INTERSECT (IN equivalent + native INTERSECT) | books both reserved and treated |
| Q16 | MINUS (LEFT JOIN … IS NULL + native EXCEPT) | books never viewed |
| Q17 | VIEWS: create, select/insert/update through a view, WITH CHECK OPTION, CREATE OR REPLACE, DROP VIEW | |
| Q18 | lossless-join check | join count = Reservation count (14 = 14) |

---

## 9. The 18 integrity tests (file 04)

| Test | Constraint | What happens |
|---|---|---|
| 1 | PRIMARY KEY | duplicate category_id → **Error 1062** |
| 2–3 | UNIQUE | duplicate email / shelf location → **1062** |
| 4 | NOT NULL | book without a title → **1048** |
| 5–6 | FOREIGN KEY (insert/update) | category 99 doesn't exist → **1452** |
| 7 | FOREIGN KEY (delete parent) | delete a category that has books → **1451** |
| 8–11 | CHECK | wrong dates, negative value, death < birth, time_out < time_in → **3819** |
| 12 | ENUM | condition 'Broken' → **1265** |
| 13 | DEFAULT | new desk gets has_magnifier = 0, is_active = 1 automatically (accepted) |
| 14–15 | valid UPDATE / DELETE | accepted, 1 row affected |
| 16–18 | TRIGGERS | Poor book, inactive desk, deleting a rare book → **1644** (custom SIGNAL message) |

Result: **18 of 18 behaved as expected.**

---

## 10. Likely viva questions, with short answers

**Basics**
1. **What is a DBMS?** Software to store, retrieve and manage data safely, with integrity, security, concurrency and recovery.
2. **Primary key vs unique key?** A PK is unique and NOT NULL, and a table has only one. A UNIQUE key also blocks duplicates but allows NULL, and there can be many (e.g. email, id_proof_no).
3. **Foreign key?** A column that must match a PK in another table. It enforces **referential integrity**.
4. **Candidate key / super key?** A super key is any set of columns that identifies a row. A candidate key is a *minimal* super key. Reader has three candidate keys: reader_id, email and id_proof_no. We chose reader_id as the PK.
5. **Composite key?** A PK made of two or more columns, like Book_Author(book_id, author_id).
6. **ON DELETE CASCADE vs RESTRICT?** CASCADE deletes the child rows too (Book_Author). RESTRICT, the default, refuses the delete (Test 7: can't delete a category that has books).
7. **DDL vs DML?** DDL defines structure (CREATE, ALTER, DROP). DML changes data (INSERT, UPDATE, DELETE).
8. **DELETE vs TRUNCATE vs DROP?** DELETE removes rows, can use WHERE and can be rolled back. TRUNCATE empties the whole table quickly. DROP removes the table itself.
9. **WHERE vs HAVING?** WHERE filters rows before grouping. HAVING filters groups after GROUP BY (it can use COUNT and SUM).
10. **UNION vs UNION ALL?** UNION removes duplicates; UNION ALL keeps them and is faster.
11. **INNER vs LEFT vs RIGHT join?** INNER returns only matching rows. LEFT returns all rows from the left table plus matches (NULL where none). RIGHT is the opposite.
12. **Does MySQL have FULL OUTER JOIN?** No. We used LEFT JOIN UNION RIGHT JOIN (Q12). INTERSECT and EXCEPT exist natively since MySQL 8.0.31, and we also showed the IN / LEFT JOIN equivalents.
13. **Correlated subquery?** An inner query that uses a column of the outer query, so it runs once per outer row. Example in UC22: books worth more than their own category's average.
14. **What is an index?** A structure that speeds up searching (Q2 adds an index on Book.title). PK and UNIQUE columns are indexed automatically.

**Normalization**
15. **Why normalize?** To remove redundancy and the update, insert and delete anomalies.
16. **3NF vs BCNF?** 3NF allows X → Y when Y is a prime attribute. BCNF requires every determinant X to be a super key. BCNF is stricter. (Our report has an example that is in 3NF but not BCNF.)
17. **Functional dependency?** X → Y means equal X values always give equal Y values (book_id → title).
18. **Lossless join?** Joining the decomposed tables gives back exactly the original rows. Test: the common attribute is a key of one of the two tables.

**Procedural SQL**
19. **Procedure vs function?** A function **returns one value** and can be used inside SELECT. A procedure is called with CALL, can return result sets, and can have IN/OUT parameters.
20. **Trigger?** Code that runs **automatically** on INSERT, UPDATE or DELETE, either BEFORE or AFTER. We have 7.
21. **BEFORE vs AFTER trigger?** BEFORE can check or change the NEW values before saving (UC5, UC6). AFTER reacts once the row is saved (audit log, UC7).
22. **OLD and NEW?** NEW is the row being inserted or updated. OLD is the row before an update or delete.
23. **Why DELIMITER $$?** The body contains `;`, so we change the delimiter temporarily so Workbench sends the whole CREATE … END as one statement.
24. **SIGNAL?** Raises our own error with a message (SQLSTATE '45000'), e.g. "Rare book records cannot be deleted".
25. **EXIT HANDLER vs CONTINUE HANDLER?** EXIT stops the procedure after handling the error. CONTINUE carries on. We use EXIT FOR SQLEXCEPTION and CONTINUE FOR NOT FOUND in cursors.
26. **GET DIAGNOSTICS?** Reads the error message inside the handler. We call it **before** ROLLBACK, because ROLLBACK clears it.
27. **Cursor?** Processes a query result **one row at a time**: DECLARE → OPEN → FETCH in a LOOP → CLOSE. A NOT FOUND handler ends the loop.
28. **Transaction and ACID?** A group of statements that all succeed or all fail: START TRANSACTION … COMMIT / ROLLBACK. **A**tomicity, **C**onsistency, **I**solation, **D**urability. Example: UC14 must insert the visit and complete the reservation together.
29. **View?** A saved SELECT that acts like a virtual table. **WITH CHECK OPTION** blocks an insert or update through the view that would not satisfy the view's WHERE condition (Q17).
30. **ROW_COUNT()?** The number of rows changed by the last statement (UC15, UC17).

**About our design**
31. **Why AUTO_INCREMENT IDs?** Simple surrogate keys that never change, unlike names or emails.
32. **Why ENUM for condition and status?** Only fixed values are allowed (domain integrity). Test 12 shows 'Broken' being rejected.
33. **Why enforce rules with triggers and procedures instead of an application?** There is no front end. Rules inside the database can't be bypassed, whoever inserts the data.
34. **Which MySQL version, and why does it matter?** 8.0.46. CHECK constraints are enforced from 8.0.16, and INTERSECT / EXCEPT exist from 8.0.31.
35. **What is the Audit_Log for?** Accountability: every booking and status change is recorded automatically with a timestamp.

---

## 11. Before the viva: checklist

- [ ] Run 01 → 05 once on the lab or your own PC the day before. MySQL service running, Workbench connects.
- [ ] Know the root password of the machine you'll use.
- [ ] Keep the report PDF open on page 9 (the ER diagrams).
- [ ] Each member should be able to explain **any** part. A suggested split for answering:
  - **Aditya:** requirements, ER diagram, normalization (Ch 1–7)
  - **Shikhar:** tables, constraints, queries Q1–Q18, integrity tests (Ch 8, 10)
  - **Arjun:** functions, triggers, procedures, cursors, transactions (Ch 9)
- [ ] If something errors during the demo, stay calm: re-run **01 → 02 → 03** and try again.
