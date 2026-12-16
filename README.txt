=====================================================================
 LIBRARY RARE BOOK ARCHIVE & READING DESK SYSTEM  -  MySQL DBMS Project
 Team: Aditya Sharma (2510992773), Shikhar Sharma (2510992726),
       Arjun Sheoran (2510993834)
=====================================================================

FILES (run in this order)
-------------------------
 01_schema.sql           Creates database `rare_book_archive` and 11 tables
 02_sample_data.sql      Inserts sample rows into every table
 03_use_cases.sql        22 use cases: functions, triggers, procedures,
                         exception handling, transactions, cursors, views
 04_integrity_tests.sql  18 data integrity / validation tests
                         (PK, UNIQUE, NOT NULL, FK, CHECK, DEFAULT, triggers)
 05_sql_queries.sql      ALTER, DROP, UPDATE, DELETE, WHERE/ORDER BY,
                         aggregates, GROUP BY/HAVING, all joins,
                         subqueries, UNION/INTERSECT/MINUS, views

 Project_Report_Rare_Book_Archive.pdf / .docx   final report (40 pages)
 ER_Diagram.png                                 ER diagram image
 _build\                                        scripts that generate the report

HOW TO RUN IN MYSQL WORKBENCH
-----------------------------
 1. Open Workbench -> connect to Local instance (root).
 2. File -> Open SQL Script -> 01_schema.sql -> click the lightning
    icon (Execute all).  Do the same for 02 and then 03.
 3. Each SELECT / CALL opens its own "Result" tab at the bottom - these
    are your output screenshots for the report.
 4. For 04_integrity_tests.sql put the cursor on ONE test and press
    Ctrl+Enter.  The red error appears in the Output panel - screenshot it.
 5. Run 05_sql_queries.sql with the lightning icon (Execute all).
 6. To start fresh at any time, run 01 -> 02 -> 03 -> 04 -> 05 again
    (01 drops and recreates the whole database).

 Tip for screenshots in a specific use case: select only that block of
 code with the mouse and press Ctrl+Shift+Enter (execute selection).

---------------------------------------------------------------------
 ENTITIES AND RELATIONSHIPS (for the ER diagram)
---------------------------------------------------------------------
 Entity               Primary key        Important attributes
 Category             category_id        category_name (unique)
 Author               author_id          author_name, nationality, birth/death year
 Book                 book_id            title, publication_year, shelf_location (unique),
                                         book_condition, rarity_level, estimated_value,
                                         is_available
 Staff                staff_id           staff_name, role, email (unique)
 Preservation_Record  record_id          treatment_date, treatment_type,
                                         condition_after, next_check_date
 Reader               reader_id          reader_name, email (unique), id_proof_no (unique),
                                         institution, reg_date, status
 Reading_Desk         desk_id            desk_code (unique), location, has_magnifier, is_active
 Reservation          reservation_id     res_date, time_slot, status
 Access_Log           log_id             time_in, time_out, remarks
 Audit_Log            audit_id           table_name, action, details (filled by triggers)

 Relationship                         Cardinality   Implemented by
 Category  - contains   - Book        1 : N         Book.category_id (FK)
 Book      - written by - Author      M : N         Book_Author (book_id, author_id)
 Book      - undergoes  - Preservation 1 : N        Preservation_Record.book_id (FK)
 Staff     - performs   - Preservation 1 : N        Preservation_Record.staff_id (FK)
 Reader    - makes      - Reservation 1 : N         Reservation.reader_id (FK)
 Book      - reserved in- Reservation 1 : N         Reservation.book_id (FK)
 Desk      - assigned to- Reservation 1 : N         Reservation.desk_id (FK)
 Reservation - results in - Access_Log 1 : 0..1     Access_Log.reservation_id (FK)
 Reader / Book - Access_Log           1 : N         Access_Log.reader_id / book_id (FK)

 Reservation is effectively the relationship "Reader reads Book at Desk"
 (a ternary relationship turned into its own table).

---------------------------------------------------------------------
 NORMALIZATION (for the report)
---------------------------------------------------------------------
 Start: one big table
   (book, title, category, author1, author2, reader, reader_email,
    desk, date, slot, treatment, conservator ...)

 1NF  Remove repeating groups / multi-valued attributes.
      A book with two authors (Halley Comet Chart) would need author1,
      author2 columns -> moved to a separate Book_Author table so every
      cell holds one atomic value.

 2NF  Remove partial dependencies (non-key column depending on only part
      of a composite key).  In Book_Author(book_id, author_id) the author's
      name depends only on author_id, and the title only on book_id ->
      split into Author and Book.  Book_Author keeps only the two keys.

 3NF  Remove transitive dependencies (non-key -> non-key).
      In a Reservation row, reader_email depends on reader_id, not on
      reservation_id; category_name depends on category_id inside Book.
      -> Reader, Category, Staff and Reading_Desk are separate tables and
      are referenced only through foreign keys.

 BCNF Every determinant is a candidate key: e.g. in Reader both reader_id
      and email determine the row, and both are keys (PK / UNIQUE).

---------------------------------------------------------------------
 USE CASE LIST  (what each one shows)
---------------------------------------------------------------------
 PART A - FUNCTIONS
 UC1  fn_reader_visit_count      count a reader's visits
 UC2  fn_reader_level            Gold / Silver / New   (IF-ELSEIF)
 UC3  fn_days_to_next_check      days until next preservation check
 UC4  fn_book_authors            all authors of a book (M:N + GROUP_CONCAT)

 PART B - TRIGGERS
 UC5  trg_reader_before_insert   clean email / ID proof before saving
 UC6  trg_reservation_before_insert  block Poor book / inactive desk (SIGNAL)
 UC7  trg_reservation_after_insert/update  automatic audit trail
 UC8  trg_preservation_after_insert  update book condition automatically
 UC9  trg_reader_after_update    suspended reader -> cancel future bookings
 UC10 trg_book_before_delete     rare books can never be deleted

 PART C - PROCEDURES, EXCEPTION HANDLING, TRANSACTIONS
 UC11 sp_register_reader         EXIT HANDLER FOR 1062 (duplicate)
 UC12 sp_make_reservation        7 business rules, SIGNAL, GET DIAGNOSTICS
 UC13 sp_cancel_reservation      CASE statement
 UC14 sp_record_visit            TRANSACTION with COMMIT / ROLLBACK
 UC15 sp_send_for_preservation   TRANSACTION, ROW_COUNT()
 UC16 sp_return_from_preservation  role check + fires trigger UC8
 UC17 sp_change_reader_status    fires trigger UC9

 PART D - CURSORS
 UC18 sp_preservation_due_report cursor + LOOP + CASE + temporary table
 UC19 sp_expire_memberships      cursor + WHILE loop
 UC20 sp_desk_usage_report       parameterised report with cursor + LOOP

 PART E - VIEWS AND QUERIES
 UC21 vw_book_catalogue + sp_search_books
 UC22 vw_reader_activity + JOIN / GROUP BY / HAVING / subqueries
