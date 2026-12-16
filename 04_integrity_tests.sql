-- =====================================================================
--  Library Rare Book Archive & Reading Desk System
--  File 04 : DATA INTEGRITY AND VALIDATION TESTING
--
--  Valid and invalid inputs.  Most statements below are MEANT to fail.
--  In MySQL Workbench click on ONE test and press Ctrl+Enter to run only
--  that statement, then screenshot the Output panel.
--  Run after 01, 02 and 03.
-- =====================================================================
USE rare_book_archive;
SET SQL_SAFE_UPDATES = 0;   -- MySQL Workbench blocks UPDATE/DELETE without a key in WHERE otherwise

-- Test 1 (PRIMARY KEY): insert a duplicate primary key value
INSERT INTO Category (category_id, category_name) VALUES (1, 'Pamphlet');
-- Expected: rejected - Error 1062 duplicate entry for PRIMARY

-- Test 2 (UNIQUE): register a second reader with an existing email
INSERT INTO Reader (reader_name, email, id_proof_no, reg_date)
VALUES ('Fake Aditya', 'aditya.s@chitkara.edu.in', 'AADH-9999', CURDATE());
-- Expected: rejected - Error 1062 duplicate entry for email

-- Test 3 (UNIQUE): two books on the same shelf location
INSERT INTO Book (title, category_id, shelf_location) VALUES ('Another Book', 1, 'RB-A01');
-- Expected: rejected - Error 1062 duplicate entry for shelf_location

-- Test 4 (NOT NULL): insert a book without a title
INSERT INTO Book (title, category_id, shelf_location) VALUES (NULL, 1, 'RB-Z96');
-- Expected: rejected - Error 1048 column 'title' cannot be null

-- Test 5 (FOREIGN KEY): book with a category that does not exist
INSERT INTO Book (title, category_id, shelf_location) VALUES ('Fake Book', 99, 'RB-Z99');
-- Expected: rejected - Error 1452 foreign key constraint fails

-- Test 6 (FOREIGN KEY): update a book to a category that does not exist
UPDATE Book SET category_id = 50 WHERE book_id = 3;
-- Expected: rejected - Error 1452 foreign key constraint fails

-- Test 7 (FOREIGN KEY): delete a category that still has books
DELETE FROM Category WHERE category_id = 1;
-- Expected: rejected - Error 1451 cannot delete a parent row

-- Test 8 (CHECK): next check date before treatment date
INSERT INTO Preservation_Record (book_id, staff_id, treatment_date, treatment_type, condition_after, next_check_date)
VALUES (1, 2, '2026-05-01', 'Cleaning', 'Good', '2026-01-01');
-- Expected: rejected - Error 3819 check constraint chk_pr_dates violated

-- Test 9 (CHECK): negative book value
INSERT INTO Book (title, category_id, shelf_location, estimated_value) VALUES ('Cheap Book', 1, 'RB-Z98', -500);
-- Expected: rejected - Error 3819 check constraint violated

-- Test 10 (CHECK): update an author's death year to before the birth year
UPDATE Author SET death_year = 1500 WHERE author_id = 2;
-- Expected: rejected - Error 3819 check constraint chk_author_years violated

-- Test 11 (CHECK): visit whose time-out is before its time-in
INSERT INTO Access_Log (reader_id, book_id, time_in, time_out)
VALUES (1, 1, '2026-11-01 12:00:00', '2026-11-01 10:00:00');
-- Expected: rejected - Error 3819 check constraint chk_log_time violated

-- Test 12 (ENUM): invalid condition value
INSERT INTO Book (title, category_id, shelf_location, book_condition) VALUES ('Odd Book', 1, 'RB-Z97', 'Broken');
-- Expected: rejected - Error 1265 data truncated for column book_condition

-- Test 13 (DEFAULT): add a desk giving only code and location
INSERT INTO Reading_Desk (desk_code, location) VALUES ('D-06', 'Annex Room');
SELECT desk_code, location, has_magnifier, is_active FROM Reading_Desk WHERE desk_code = 'D-06';
-- Expected: accepted - has_magnifier gets DEFAULT 0 and is_active gets DEFAULT 1

-- Test 14 (UPDATE): valid update of the new desk
UPDATE Reading_Desk SET has_magnifier = TRUE WHERE desk_code = 'D-06';
-- Expected: accepted - 1 row affected

-- Test 15 (DELETE): valid delete of the new desk (no reservations use it)
DELETE FROM Reading_Desk WHERE desk_code = 'D-06';
-- Expected: accepted - 1 row affected

-- Test 16 (TRIGGER): reserve a book that is in POOR condition
INSERT INTO Reservation (reader_id, book_id, desk_id, res_date, time_slot)
VALUES (1, 4, 1, DATE_ADD(CURDATE(), INTERVAL 5 DAY), 'Morning');
-- Expected: rejected - Error 1644 Book is in POOR condition and cannot be reserved

-- Test 17 (TRIGGER): use a desk that is under maintenance
INSERT INTO Reservation (reader_id, book_id, desk_id, res_date, time_slot)
VALUES (1, 1, 5, DATE_ADD(CURDATE(), INTERVAL 5 DAY), 'Morning');
-- Expected: rejected - Error 1644 Selected reading desk is not active

-- Test 18 (TRIGGER): try to delete a rare book
DELETE FROM Book WHERE book_id = 1;
-- Expected: rejected - Error 1644 Rare book records cannot be deleted from the archive
