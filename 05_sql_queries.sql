-- =====================================================================
--  Library Rare Book Archive & Reading Desk System
--  File 05 : SQL IMPLEMENTATION QUERIES
--            ALTER, DROP, UPDATE, DELETE, SELECT, aggregates, GROUP BY,
--            joins, subqueries, set operations, views
--  Run after 01, 02 and 03.
-- =====================================================================
USE rare_book_archive;
SET SQL_SAFE_UPDATES = 0;   -- MySQL Workbench blocks UPDATE/DELETE without a key in WHERE otherwise
DROP TABLE IF EXISTS Expired_Reader_Archive;
DROP VIEW  IF EXISTS vw_upcoming_reservations;
DROP VIEW  IF EXISTS vw_active_readers;


-- ---------------------------------------------------------------------
-- Q1 : ALTER TABLE - The library wants a separate archive table of readers
--      whose membership is no longer active.  Create it from Reader and
--      then change its structure with ALTER (add key, add column,
--      modify column, rename column).
-- ---------------------------------------------------------------------
CREATE TABLE Expired_Reader_Archive AS
SELECT reader_id, reader_name, email, status
FROM Reader
WHERE status <> 'Active';

ALTER TABLE Expired_Reader_Archive ADD PRIMARY KEY (reader_id);
ALTER TABLE Expired_Reader_Archive ADD COLUMN archived_on DATE;
ALTER TABLE Expired_Reader_Archive MODIFY reader_name VARCHAR(150) NOT NULL;
ALTER TABLE Expired_Reader_Archive RENAME COLUMN email TO contact_email;
UPDATE Expired_Reader_Archive SET archived_on = CURDATE();

DESCRIBE Expired_Reader_Archive;
SELECT * FROM Expired_Reader_Archive;


-- ---------------------------------------------------------------------
-- Q2 : ALTER TABLE on a main table - Book titles are searched often, so
--      add an index on Book(title) and confirm it exists.
-- ---------------------------------------------------------------------
ALTER TABLE Book ADD INDEX idx_book_title (title);

SELECT INDEX_NAME, COLUMN_NAME, NON_UNIQUE
FROM information_schema.STATISTICS
WHERE TABLE_SCHEMA = 'rare_book_archive' AND TABLE_NAME = 'book'
ORDER BY INDEX_NAME;


-- ---------------------------------------------------------------------
-- Q3 : DROP - Remove a column, an index and finally the whole archive
--      table once it is no longer needed (DROP COLUMN, DROP INDEX,
--      DROP TABLE).
-- ---------------------------------------------------------------------
ALTER TABLE Expired_Reader_Archive DROP COLUMN archived_on;
DESCRIBE Expired_Reader_Archive;

DROP INDEX idx_book_title ON Book;
DROP TABLE Expired_Reader_Archive;

SELECT COUNT(*) AS archive_tables_left
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'rare_book_archive' AND TABLE_NAME = 'expired_reader_archive';


-- ---------------------------------------------------------------------
-- Q4 : UPDATE - (a) a staff member changes her phone number;
--      (b) the insurance value of every 'Unique' book is raised by 5%.
-- ---------------------------------------------------------------------
UPDATE Staff SET phone = '9876511111' WHERE staff_name = 'Priya Nair';
SELECT staff_id, staff_name, phone FROM Staff WHERE staff_name = 'Priya Nair';

SELECT book_id, title, estimated_value FROM Book WHERE rarity_level = 'Unique';    -- before
UPDATE Book SET estimated_value = estimated_value * 1.05 WHERE rarity_level = 'Unique';
SELECT book_id, title, estimated_value FROM Book WHERE rarity_level = 'Unique';    -- after


-- ---------------------------------------------------------------------
-- Q5 : DELETE - (a) remove old cancelled reservations from the past;
--      (b) remove a reader who registered by mistake and never booked.
-- ---------------------------------------------------------------------
SELECT reservation_id, reader_id, res_date, status FROM Reservation
WHERE status = 'Cancelled' AND res_date < CURDATE();                               -- before
DELETE FROM Reservation WHERE status = 'Cancelled' AND res_date < CURDATE();
SELECT COUNT(*) AS old_cancelled_left FROM Reservation
WHERE status = 'Cancelled' AND res_date < CURDATE();                               -- after

DELETE FROM Reader WHERE reader_id = 9
  AND reader_id NOT IN (SELECT reader_id FROM Reservation);
SELECT reader_id, reader_name FROM Reader ORDER BY reader_id;


-- ---------------------------------------------------------------------
-- Q6 : SELECT with WHERE and ORDER BY
-- ---------------------------------------------------------------------
-- (a) Books printed before 1700, oldest first
SELECT book_id, title, publication_year, language
FROM Book
WHERE publication_year < 1700
ORDER BY publication_year ASC;

-- (b) Active readers of Chitkara University in alphabetical order
SELECT reader_id, reader_name, email
FROM Reader
WHERE institution = 'Chitkara University' AND status = 'Active'
ORDER BY reader_name;

-- (c) Books worth between 10 and 50 lakh, costliest first (BETWEEN)
SELECT title, rarity_level, estimated_value
FROM Book
WHERE estimated_value BETWEEN 1000000 AND 5000000
ORDER BY estimated_value DESC;

-- (d) Books in Latin or Sanskrit whose title contains 'a' (IN + LIKE)
SELECT title, language
FROM Book
WHERE language IN ('Latin', 'Sanskrit') AND title LIKE '%a%'
ORDER BY language, title;


-- ---------------------------------------------------------------------
-- Q7 : Aggregate functions COUNT, SUM, AVG, MIN, MAX
-- ---------------------------------------------------------------------
SELECT COUNT(*)                       AS total_books,
       SUM(estimated_value)           AS total_value,
       ROUND(AVG(estimated_value), 2) AS average_value,
       MIN(estimated_value)           AS cheapest,
       MAX(estimated_value)           AS costliest,
       MIN(publication_year)          AS oldest_year,
       MAX(publication_year)          AS newest_year
FROM Book;

SELECT COUNT(*)                                                   AS total_visits,
       SUM(TIMESTAMPDIFF(MINUTE, time_in, time_out))              AS total_minutes,
       ROUND(AVG(TIMESTAMPDIFF(MINUTE, time_in, time_out)), 1)    AS avg_minutes,
       MIN(TIMESTAMPDIFF(MINUTE, time_in, time_out))              AS shortest_visit,
       MAX(TIMESTAMPDIFF(MINUTE, time_in, time_out))              AS longest_visit
FROM Access_Log;


-- ---------------------------------------------------------------------
-- Q8 : GROUP BY and HAVING
-- ---------------------------------------------------------------------
-- (a) Number of books and average value for each rarity level
SELECT rarity_level, COUNT(*) AS books, ROUND(AVG(estimated_value), 2) AS avg_value
FROM Book
GROUP BY rarity_level
ORDER BY books DESC;

-- (b) Institutions that have more than one registered reader
SELECT institution, COUNT(*) AS readers
FROM Reader
GROUP BY institution
HAVING COUNT(*) > 1;

-- (c) Readers with at least 2 visits
SELECT reader_id, COUNT(*) AS visits
FROM Access_Log
GROUP BY reader_id
HAVING COUNT(*) >= 2
ORDER BY visits DESC;


-- ---------------------------------------------------------------------
-- Q9 : INNER JOIN - full details of every reservation (reader, book, desk)
-- ---------------------------------------------------------------------
SELECT r.reservation_id, rd.reader_name, b.title, d.desk_code, r.res_date, r.time_slot, r.status
FROM Reservation r
INNER JOIN Reader       rd ON rd.reader_id = r.reader_id
INNER JOIN Book         b  ON b.book_id    = r.book_id
INNER JOIN Reading_Desk d  ON d.desk_id    = r.desk_id
ORDER BY r.res_date, r.reservation_id;


-- ---------------------------------------------------------------------
-- Q10 : LEFT JOIN - every book with its number of preservation treatments,
--       including books that were never treated.
-- ---------------------------------------------------------------------
SELECT b.book_id, b.title, COUNT(p.record_id) AS treatments
FROM Book b
LEFT JOIN Preservation_Record p ON p.book_id = b.book_id
GROUP BY b.book_id, b.title
ORDER BY treatments, b.book_id;


-- ---------------------------------------------------------------------
-- Q11 : RIGHT JOIN - every reading desk with its number of reservations,
--       including desks that were never booked.
-- ---------------------------------------------------------------------
SELECT d.desk_code, d.location, COUNT(r.reservation_id) AS reservations
FROM Reservation r
RIGHT JOIN Reading_Desk d ON d.desk_id = r.desk_id
GROUP BY d.desk_id, d.desk_code, d.location
ORDER BY d.desk_code;


-- ---------------------------------------------------------------------
-- Q12 : FULL OUTER JOIN equivalent - MySQL has no FULL OUTER JOIN, so it
--       is written as LEFT JOIN  UNION  RIGHT JOIN.  Shows every reader and
--       every visit; readers without visits appear with NULLs.
-- ---------------------------------------------------------------------
SELECT rd.reader_id, rd.reader_name, a.log_id, a.book_id
FROM Reader rd
LEFT JOIN Access_Log a ON a.reader_id = rd.reader_id
UNION
SELECT rd.reader_id, rd.reader_name, a.log_id, a.book_id
FROM Reader rd
RIGHT JOIN Access_Log a ON a.reader_id = rd.reader_id
ORDER BY reader_id, log_id;


-- ---------------------------------------------------------------------
-- Q13 : Nested queries and subqueries
-- ---------------------------------------------------------------------
-- (a) Single-row subquery: the most valuable book
SELECT title, estimated_value
FROM Book
WHERE estimated_value = (SELECT MAX(estimated_value) FROM Book);

-- (b) Nested subquery (2 levels): readers who have reserved a 'Unique' book
SELECT reader_id, reader_name
FROM Reader
WHERE reader_id IN (SELECT reader_id FROM Reservation
                    WHERE book_id IN (SELECT book_id FROM Book WHERE rarity_level = 'Unique'));

-- (c) NOT IN: books that have never been reserved
SELECT book_id, title
FROM Book
WHERE book_id NOT IN (SELECT book_id FROM Reservation);

-- (d) EXISTS: staff who have done at least one treatment
SELECT staff_id, staff_name, role
FROM Staff s
WHERE EXISTS (SELECT 1 FROM Preservation_Record p WHERE p.staff_id = s.staff_id);

-- (e) ALL: books older than every book in the 'First Edition' category
SELECT title, publication_year
FROM Book
WHERE publication_year < ALL (SELECT publication_year FROM Book WHERE category_id = 2);

-- (f) Subquery in FROM (derived table): average visits per active visitor
SELECT ROUND(AVG(v.visits), 2) AS avg_visits_per_visitor
FROM (SELECT reader_id, COUNT(*) AS visits FROM Access_Log GROUP BY reader_id) AS v;


-- ---------------------------------------------------------------------
-- Q14 : UNION - one contact list of all people in the system
--       (readers and staff).  UNION removes duplicates, UNION ALL keeps them.
-- ---------------------------------------------------------------------
SELECT reader_name AS person, email, 'Reader' AS type FROM Reader
UNION
SELECT staff_name, email, role FROM Staff
ORDER BY type, person;

SELECT 'UNION' AS operation, COUNT(*) AS total_rows
FROM (SELECT institution FROM Reader UNION SELECT institution FROM Reader) t
UNION ALL
SELECT 'UNION ALL', COUNT(*)
FROM (SELECT institution FROM Reader UNION ALL SELECT institution FROM Reader) t;


-- ---------------------------------------------------------------------
-- Q15 : INTERSECT equivalent - books that were BOTH reserved by a reader
--       AND treated by a conservator.  Written with IN (works on every
--       MySQL version); MySQL 8.0.31+ also supports INTERSECT directly.
-- ---------------------------------------------------------------------
SELECT DISTINCT book_id FROM Reservation
WHERE book_id IN (SELECT book_id FROM Preservation_Record)
ORDER BY book_id;

SELECT book_id FROM Reservation
INTERSECT
SELECT book_id FROM Preservation_Record
ORDER BY book_id;


-- ---------------------------------------------------------------------
-- Q16 : MINUS equivalent - books in the catalogue that nobody has viewed
--       yet (Book MINUS Access_Log).  Written with LEFT JOIN ... IS NULL;
--       MySQL 8.0.31+ also supports EXCEPT directly.
-- ---------------------------------------------------------------------
SELECT b.book_id, b.title
FROM Book b
LEFT JOIN Access_Log a ON a.book_id = b.book_id
WHERE a.log_id IS NULL
ORDER BY b.book_id;

SELECT book_id FROM Book
EXCEPT
SELECT book_id FROM Access_Log
ORDER BY book_id;


-- ---------------------------------------------------------------------
-- Q17 : Views - create views and perform operations on them
--       (SELECT, INSERT and UPDATE through a view, WITH CHECK OPTION,
--        CREATE OR REPLACE, DROP VIEW).
-- ---------------------------------------------------------------------
-- (a) A join view for the reading-room supervisor
CREATE VIEW vw_upcoming_reservations AS
SELECT r.reservation_id, rd.reader_name, b.title, d.desk_code, r.res_date, r.time_slot
FROM Reservation r
JOIN Reader rd       ON rd.reader_id = r.reader_id
JOIN Book b          ON b.book_id    = r.book_id
JOIN Reading_Desk d  ON d.desk_id    = r.desk_id
WHERE r.status = 'Booked' AND r.res_date >= CURDATE();

SELECT * FROM vw_upcoming_reservations ORDER BY res_date;

-- (b) A simple (updatable) view with CHECK OPTION
CREATE VIEW vw_active_readers AS
SELECT reader_id, reader_name, email, institution, id_proof_no, reg_date, status
FROM Reader
WHERE status = 'Active'
WITH CHECK OPTION;

-- INSERT through the view
INSERT INTO vw_active_readers (reader_name, email, institution, id_proof_no, reg_date, status)
VALUES ('Mehak Arora', 'mehak.a@chitkara.edu.in', 'Chitkara University', 'AADH-1011', CURDATE(), 'Active');

-- UPDATE through the view
UPDATE vw_active_readers SET institution = 'Chitkara University, Punjab'
WHERE reader_name = 'Mehak Arora';

SELECT * FROM vw_active_readers ORDER BY reader_id;

-- (c) CREATE OR REPLACE changes the definition of an existing view
CREATE OR REPLACE VIEW vw_upcoming_reservations AS
SELECT r.reservation_id, rd.reader_name, b.title, d.desk_code, d.location, r.res_date, r.time_slot
FROM Reservation r
JOIN Reader rd       ON rd.reader_id = r.reader_id
JOIN Book b          ON b.book_id    = r.book_id
JOIN Reading_Desk d  ON d.desk_id    = r.desk_id
WHERE r.status = 'Booked' AND r.res_date >= CURDATE();

SELECT * FROM vw_upcoming_reservations ORDER BY res_date;

-- (d) List all views, then drop one
SELECT TABLE_NAME AS view_name
FROM information_schema.VIEWS
WHERE TABLE_SCHEMA = 'rare_book_archive'
ORDER BY TABLE_NAME;

DROP VIEW vw_upcoming_reservations;

SELECT TABLE_NAME AS view_name
FROM information_schema.VIEWS
WHERE TABLE_SCHEMA = 'rare_book_archive'
ORDER BY TABLE_NAME;


-- ---------------------------------------------------------------------
-- Q18 : Lossless-join check - joining the decomposed tables Reservation,
--       Reader, Book and Reading_Desk gives back exactly the same number
--       of rows as Reservation, with no extra (spurious) rows.
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM Reservation) AS rows_in_reservation,
       (SELECT COUNT(*)
        FROM Reservation r
        JOIN Reader rd      ON rd.reader_id = r.reader_id
        JOIN Book b         ON b.book_id    = r.book_id
        JOIN Reading_Desk d ON d.desk_id    = r.desk_id) AS rows_after_join;
