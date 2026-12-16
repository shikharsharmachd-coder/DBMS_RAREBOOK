-- =====================================================================
--  Library Rare Book Archive & Reading Desk System
--  File 03 : USE CASES (Procedural SQL)
--
--  PART A  Functions ........................ UC1  - UC4
--  PART B  Triggers ......................... UC5  - UC10
--  PART C  Stored procedures, exception
--          handling and transactions ........ UC11 - UC17
--  PART D  Cursors .......................... UC18 - UC20
--  PART E  Views and report queries ......... UC21 - UC22
--
--  Every procedure catches its own errors (EXIT HANDLER) and prints a
--  message, so this whole file runs from top to bottom without stopping.
--  Statements that are SUPPOSED to fail (trigger errors) are kept
--  separately in 04_integrity_tests.sql.
-- =====================================================================
USE rare_book_archive;
SET SQL_SAFE_UPDATES = 0;   -- MySQL Workbench blocks UPDATE/DELETE without a key in WHERE otherwise

-- Drop old objects so the file can be run again safely
DROP FUNCTION  IF EXISTS fn_reader_visit_count;
DROP FUNCTION  IF EXISTS fn_reader_level;
DROP FUNCTION  IF EXISTS fn_days_to_next_check;
DROP FUNCTION  IF EXISTS fn_book_authors;
DROP TRIGGER   IF EXISTS trg_reader_before_insert;
DROP TRIGGER   IF EXISTS trg_reservation_before_insert;
DROP TRIGGER   IF EXISTS trg_reservation_after_insert;
DROP TRIGGER   IF EXISTS trg_reservation_after_update;
DROP TRIGGER   IF EXISTS trg_preservation_after_insert;
DROP TRIGGER   IF EXISTS trg_reader_after_update;
DROP TRIGGER   IF EXISTS trg_book_before_delete;
DROP PROCEDURE IF EXISTS sp_register_reader;
DROP PROCEDURE IF EXISTS sp_make_reservation;
DROP PROCEDURE IF EXISTS sp_cancel_reservation;
DROP PROCEDURE IF EXISTS sp_record_visit;
DROP PROCEDURE IF EXISTS sp_send_for_preservation;
DROP PROCEDURE IF EXISTS sp_return_from_preservation;
DROP PROCEDURE IF EXISTS sp_change_reader_status;
DROP PROCEDURE IF EXISTS sp_preservation_due_report;
DROP PROCEDURE IF EXISTS sp_expire_memberships;
DROP PROCEDURE IF EXISTS sp_desk_usage_report;
DROP PROCEDURE IF EXISTS sp_search_books;
DROP VIEW      IF EXISTS vw_book_catalogue;
DROP VIEW      IF EXISTS vw_reader_activity;


-- #####################################################################
--  PART A : FUNCTIONS
-- #####################################################################

-- ---------------------------------------------------------------------
-- UC1 : The library wants to know how many times a reader has actually
--       visited the reading room (from the access log).
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE FUNCTION fn_reader_visit_count(p_reader_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_count INT;
    SELECT COUNT(*) INTO v_count
    FROM Access_Log
    WHERE reader_id = p_reader_id;
    RETURN v_count;
END $$
DELIMITER ;

SELECT reader_id, reader_name, fn_reader_visit_count(reader_id) AS total_visits
FROM Reader;


-- ---------------------------------------------------------------------
-- UC2 : Give every reader a membership level based on visits
--       (3+ visits = Gold, 1-2 = Silver, 0 = New).  Uses IF-ELSEIF.
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE FUNCTION fn_reader_level(p_reader_id INT)
RETURNS VARCHAR(10)
READS SQL DATA
BEGIN
    DECLARE v_visits INT;
    DECLARE v_level  VARCHAR(10);

    SET v_visits = fn_reader_visit_count(p_reader_id);

    IF v_visits >= 3 THEN
        SET v_level = 'Gold';
    ELSEIF v_visits >= 1 THEN
        SET v_level = 'Silver';
    ELSE
        SET v_level = 'New';
    END IF;

    RETURN v_level;
END $$
DELIMITER ;

SELECT reader_name,
       fn_reader_visit_count(reader_id) AS visits,
       fn_reader_level(reader_id)       AS membership_level
FROM Reader
ORDER BY visits DESC;


-- ---------------------------------------------------------------------
-- UC3 : For any book, find how many days are left until its next
--       preservation check (negative value = check is overdue).
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE FUNCTION fn_days_to_next_check(p_book_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_next DATE;
    SELECT MAX(next_check_date) INTO v_next
    FROM Preservation_Record
    WHERE book_id = p_book_id;

    IF v_next IS NULL THEN
        RETURN NULL;                    -- book never treated
    END IF;
    RETURN DATEDIFF(v_next, CURDATE());
END $$
DELIMITER ;

SELECT book_id, title, fn_days_to_next_check(book_id) AS days_to_next_check
FROM Book;


-- ---------------------------------------------------------------------
-- UC4 : Show all authors of a book as one comma-separated string
--       (a book can have many authors - M:N relationship).
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE FUNCTION fn_book_authors(p_book_id INT)
RETURNS VARCHAR(500)
READS SQL DATA
BEGIN
    DECLARE v_authors VARCHAR(500);
    SELECT GROUP_CONCAT(a.author_name ORDER BY a.author_name SEPARATOR ', ')
      INTO v_authors
    FROM Book_Author ba
    JOIN Author a ON a.author_id = ba.author_id
    WHERE ba.book_id = p_book_id;
    RETURN IFNULL(v_authors, 'Unknown');
END $$
DELIMITER ;

SELECT book_id, title, fn_book_authors(book_id) AS authors FROM Book;


-- #####################################################################
--  PART B : TRIGGERS
-- #####################################################################

-- ---------------------------------------------------------------------
-- UC5 : Whenever a reader is added, store the email in lower case and
--       the ID-proof number in upper case, so duplicates can't sneak in
--       with different capital letters.  (BEFORE INSERT trigger)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_reader_before_insert
BEFORE INSERT ON Reader
FOR EACH ROW
BEGIN
    SET NEW.email       = LOWER(TRIM(NEW.email));
    SET NEW.id_proof_no = UPPER(TRIM(NEW.id_proof_no));
END $$
DELIMITER ;

-- Demo: email typed in mixed case is saved in lower case
INSERT INTO Reader (reader_name, email, phone, institution, id_proof_no, reg_date)
VALUES ('Ishaan Malhotra', '  Ishaan.M@THAPAR.edu ', '9810000009', 'Thapar Institute', 'aadh-1009', CURDATE());
SELECT reader_id, reader_name, email, id_proof_no FROM Reader WHERE reader_name = 'Ishaan Malhotra';


-- ---------------------------------------------------------------------
-- UC6 : A book in POOR condition, a book that is away for preservation,
--       or an inactive desk must never be reserved - even if someone
--       inserts directly into the table.  (BEFORE INSERT + SIGNAL)
--       Error demo -> 04_integrity_tests.sql, tests 16 and 17
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_reservation_before_insert
BEFORE INSERT ON Reservation
FOR EACH ROW
BEGIN
    DECLARE v_condition VARCHAR(20);
    DECLARE v_available BOOLEAN;
    DECLARE v_desk_ok   BOOLEAN;

    SELECT book_condition, is_available INTO v_condition, v_available
    FROM Book WHERE book_id = NEW.book_id;

    SELECT is_active INTO v_desk_ok
    FROM Reading_Desk WHERE desk_id = NEW.desk_id;

    IF v_condition = 'Poor' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Book is in POOR condition and cannot be reserved';
    END IF;

    IF v_available = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Book is currently away for preservation';
    END IF;

    IF v_desk_ok = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Selected reading desk is not active';
    END IF;
END $$
DELIMITER ;


-- ---------------------------------------------------------------------
-- UC7 : Keep an automatic audit trail of every new reservation and every
--       status change (Booked -> Completed / Cancelled).
--       (AFTER INSERT and AFTER UPDATE triggers)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_reservation_after_insert
AFTER INSERT ON Reservation
FOR EACH ROW
BEGIN
    INSERT INTO Audit_Log (table_name, action, details)
    VALUES ('Reservation', 'INSERT',
            CONCAT('Reservation #', NEW.reservation_id, ' created for reader ', NEW.reader_id,
                   ', book ', NEW.book_id, ' on ', NEW.res_date, ' (', NEW.time_slot, ')'));
END $$

CREATE TRIGGER trg_reservation_after_update
AFTER UPDATE ON Reservation
FOR EACH ROW
BEGIN
    IF OLD.status <> NEW.status THEN
        INSERT INTO Audit_Log (table_name, action, details)
        VALUES ('Reservation', 'UPDATE',
                CONCAT('Reservation #', NEW.reservation_id, ' status ',
                       OLD.status, ' -> ', NEW.status));
    END IF;
END $$
DELIMITER ;


-- ---------------------------------------------------------------------
-- UC8 : When a conservator records a new treatment, the book's condition
--       must update automatically.  If the condition is POOR the book is
--       taken out of circulation, otherwise it becomes available again.
--       (AFTER INSERT trigger that updates another table)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_preservation_after_insert
AFTER INSERT ON Preservation_Record
FOR EACH ROW
BEGIN
    UPDATE Book
    SET book_condition = NEW.condition_after,
        is_available   = (NEW.condition_after <> 'Poor')
    WHERE book_id = NEW.book_id;

    INSERT INTO Audit_Log (table_name, action, details)
    VALUES ('Book', 'UPDATE',
            CONCAT('Book #', NEW.book_id, ' condition set to ', NEW.condition_after,
                   ' after ', NEW.treatment_type));
END $$
DELIMITER ;


-- ---------------------------------------------------------------------
-- UC9 : When a reader is Suspended or Expired, all their FUTURE bookings
--       are cancelled automatically.  (AFTER UPDATE trigger)
--       Demo -> UC17
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_reader_after_update
AFTER UPDATE ON Reader
FOR EACH ROW
BEGIN
    IF OLD.status = 'Active' AND NEW.status <> 'Active' THEN
        UPDATE Reservation
        SET status = 'Cancelled'
        WHERE reader_id = NEW.reader_id
          AND status    = 'Booked'
          AND res_date >= CURDATE();

        INSERT INTO Audit_Log (table_name, action, details)
        VALUES ('Reader', 'UPDATE',
                CONCAT('Reader #', NEW.reader_id, ' status ', OLD.status, ' -> ', NEW.status,
                       '; future bookings cancelled'));
    END IF;
END $$
DELIMITER ;


-- ---------------------------------------------------------------------
-- UC10 : Rare books are permanent archive property - they must never be
--        deleted from the database.  (BEFORE DELETE trigger)
--        Error demo -> 04_integrity_tests.sql, test 18
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_book_before_delete
BEFORE DELETE ON Book
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Rare book records cannot be deleted from the archive';
END $$
DELIMITER ;


-- #####################################################################
--  PART C : STORED PROCEDURES, EXCEPTION HANDLING, TRANSACTIONS
-- #####################################################################

-- ---------------------------------------------------------------------
-- UC11 : Register a new reader.  If the email or ID proof already exists,
--        show a friendly message instead of crashing.
--        (Procedure + EXIT HANDLER for MySQL error 1062 = duplicate key)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_register_reader(
    IN p_name        VARCHAR(100),
    IN p_email       VARCHAR(100),
    IN p_phone       VARCHAR(15),
    IN p_institution VARCHAR(100),
    IN p_id_proof    VARCHAR(30)
)
BEGIN
    DECLARE EXIT HANDLER FOR 1062
    BEGIN
        SELECT CONCAT('Registration failed: a reader with email ', p_email,
                      ' or ID proof ', p_id_proof, ' already exists') AS result;
    END;

    INSERT INTO Reader (reader_name, email, phone, institution, id_proof_no, reg_date)
    VALUES (p_name, p_email, p_phone, p_institution, p_id_proof, CURDATE());

    SELECT CONCAT('Reader registered successfully. Reader ID = ', LAST_INSERT_ID()) AS result;
END $$
DELIMITER ;

-- Demo 1: success
CALL sp_register_reader('Pooja Bansal', 'pooja.b@chitkara.edu.in', '9810000010', 'Chitkara University', 'AADH-1010');
-- Demo 2: same email again (upper case) -> handled duplicate error
CALL sp_register_reader('Pooja B', 'POOJA.B@chitkara.edu.in', '9810000011', 'Chitkara University', 'AADH-2222');


-- ---------------------------------------------------------------------
-- UC12 : A reader books a desk to study a rare book on a date + slot.
--        Rules checked:  reader exists and is Active, date is not in the
--        past, book is not Poor / away, desk is active, and neither the
--        desk nor the book is already booked for that date + slot.
--        (Procedure + IF/ELSEIF + SIGNAL + EXIT HANDLER + GET DIAGNOSTICS)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_make_reservation(
    IN p_reader_id INT,
    IN p_book_id   INT,
    IN p_desk_id   INT,
    IN p_date      DATE,
    IN p_slot      VARCHAR(10)
)
BEGIN
    DECLARE v_reader_status VARCHAR(20);
    DECLARE v_condition     VARCHAR(20);
    DECLARE v_available     BOOLEAN;
    DECLARE v_desk_active   BOOLEAN;
    DECLARE v_clash         INT;
    DECLARE v_msg           VARCHAR(255);

    -- Any error (our own SIGNAL or a MySQL error) lands here
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        SELECT CONCAT('Reservation FAILED: ', v_msg) AS result;
    END;

    SELECT status INTO v_reader_status FROM Reader WHERE reader_id = p_reader_id;
    SELECT book_condition, is_available INTO v_condition, v_available
        FROM Book WHERE book_id = p_book_id;
    SELECT is_active INTO v_desk_active FROM Reading_Desk WHERE desk_id = p_desk_id;

    IF v_reader_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reader does not exist';
    ELSEIF v_reader_status <> 'Active' THEN
        SET v_msg = CONCAT('Reader membership is ', v_reader_status);
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    ELSEIF p_date < CURDATE() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot book a date in the past';
    ELSEIF v_condition IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book does not exist';
    ELSEIF v_condition = 'Poor' OR v_available = FALSE THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book is not available for reading';
    ELSEIF v_desk_active IS NULL OR v_desk_active = FALSE THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Desk does not exist or is not active';
    END IF;

    -- Desk already taken for this date + slot?
    SELECT COUNT(*) INTO v_clash FROM Reservation
    WHERE desk_id = p_desk_id AND res_date = p_date
      AND time_slot = p_slot AND status = 'Booked';
    IF v_clash > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Desk is already booked for this slot';
    END IF;

    -- Book already being read by someone else in this slot?
    SELECT COUNT(*) INTO v_clash FROM Reservation
    WHERE book_id = p_book_id AND res_date = p_date
      AND time_slot = p_slot AND status = 'Booked';
    IF v_clash > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book is already reserved for this slot';
    END IF;

    INSERT INTO Reservation (reader_id, book_id, desk_id, res_date, time_slot)
    VALUES (p_reader_id, p_book_id, p_desk_id, p_date, p_slot);

    SELECT CONCAT('Reservation confirmed. ID = ', LAST_INSERT_ID(),
                  ', date ', p_date, ', ', p_slot) AS result;
END $$
DELIMITER ;

SET @day1 = DATE_ADD(CURDATE(), INTERVAL 2 DAY);
SET @day2 = DATE_ADD(CURDATE(), INTERVAL 3 DAY);

-- Successful bookings
CALL sp_make_reservation(1, 3, 1, @day1, 'Morning');     -- Aditya
CALL sp_make_reservation(2, 5, 2, @day1, 'Morning');     -- Shikhar
CALL sp_make_reservation(3, 2, 3, @day2, 'Afternoon');   -- Arjun
CALL sp_make_reservation(7, 6, 4, @day2, 'Evening');     -- Vikram
-- Handled failures
CALL sp_make_reservation(5, 1, 1, @day2, 'Morning');     -- reader suspended
CALL sp_make_reservation(3, 7, 1, @day1, 'Morning');     -- desk D-01 already taken
CALL sp_make_reservation(8, 3, 3, @day1, 'Morning');     -- book 3 already reserved
CALL sp_make_reservation(8, 4, 3, @day1, 'Evening');     -- book in Poor condition
CALL sp_make_reservation(8, 1, 5, @day1, 'Evening');     -- desk D-05 inactive
CALL sp_make_reservation(8, 1, 1, '2020-01-01', 'Morning'); -- past date

SELECT * FROM Reservation WHERE status = 'Booked';
SELECT * FROM Audit_Log ORDER BY audit_id;          -- UC7 trigger output


-- ---------------------------------------------------------------------
-- UC13 : A reader cancels a booking.  Only a 'Booked' reservation can be
--        cancelled.  (Procedure + CASE + exception handler)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_cancel_reservation(IN p_reservation_id INT)
BEGIN
    DECLARE v_status VARCHAR(20);
    DECLARE v_msg    VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        SELECT CONCAT('Cancellation FAILED: ', v_msg) AS result;
    END;

    SELECT status INTO v_status FROM Reservation WHERE reservation_id = p_reservation_id;

    CASE
        WHEN v_status IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reservation not found';
        WHEN v_status = 'Completed' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Visit already completed, cannot cancel';
        WHEN v_status = 'Cancelled' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reservation is already cancelled';
        ELSE
            UPDATE Reservation SET status = 'Cancelled'
            WHERE reservation_id = p_reservation_id;
            SELECT CONCAT('Reservation #', p_reservation_id, ' cancelled') AS result;
    END CASE;
END $$
DELIMITER ;

-- Book an extra slot, then cancel it
CALL sp_make_reservation(8, 9, 2, @day2, 'Morning');
SET @extra = (SELECT MAX(reservation_id) FROM Reservation);
CALL sp_cancel_reservation(@extra);     -- success
CALL sp_cancel_reservation(@extra);     -- already cancelled
CALL sp_cancel_reservation(1);          -- already completed
CALL sp_cancel_reservation(999);        -- not found


-- ---------------------------------------------------------------------
-- UC14 : When a reader finishes a visit, record time-in / time-out in the
--        access log AND mark the reservation Completed.  Both changes must
--        happen together or not at all.
--        (TRANSACTION: START TRANSACTION / COMMIT / ROLLBACK)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_record_visit(
    IN p_reservation_id INT,
    IN p_time_in        DATETIME,
    IN p_time_out       DATETIME,
    IN p_remarks        VARCHAR(200)
)
BEGIN
    DECLARE v_status VARCHAR(20);
    DECLARE v_reader INT;
    DECLARE v_book   INT;
    DECLARE v_date   DATE;
    DECLARE v_msg    VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;  -- read error first
        ROLLBACK;                                          -- then undo everything
        SELECT CONCAT('Visit NOT recorded (rolled back): ', v_msg) AS result;
    END;

    SELECT status, reader_id, book_id, res_date
      INTO v_status, v_reader, v_book, v_date
    FROM Reservation WHERE reservation_id = p_reservation_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reservation not found';
    ELSEIF v_status <> 'Booked' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reservation is not in Booked state';
    ELSEIF DATE(p_time_in) <> v_date THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Visit date does not match reservation date';
    ELSEIF p_time_out <= p_time_in THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Time-out must be after time-in';
    END IF;

    START TRANSACTION;
        INSERT INTO Access_Log (reservation_id, reader_id, book_id, time_in, time_out, remarks)
        VALUES (p_reservation_id, v_reader, v_book, p_time_in, p_time_out, p_remarks);

        UPDATE Reservation SET status = 'Completed'
        WHERE reservation_id = p_reservation_id;
    COMMIT;

    SELECT CONCAT('Visit recorded for reservation #', p_reservation_id,
                  ' (', TIMESTAMPDIFF(MINUTE, p_time_in, p_time_out), ' minutes)') AS result;
END $$
DELIMITER ;

SET @r_aditya = (SELECT reservation_id FROM Reservation
                 WHERE reader_id = 1 AND status = 'Booked' ORDER BY reservation_id LIMIT 1);
-- Demo 1: success - both tables change
CALL sp_record_visit(@r_aditya, TIMESTAMP(@day1, '09:30:00'), TIMESTAMP(@day1, '11:15:00'), 'Read chapter 4');
-- Demo 2: wrong times - rolled back, nothing changes
SET @r_shikhar = (SELECT reservation_id FROM Reservation
                  WHERE reader_id = 2 AND status = 'Booked' ORDER BY reservation_id LIMIT 1);
CALL sp_record_visit(@r_shikhar, TIMESTAMP(@day1, '12:00:00'), TIMESTAMP(@day1, '10:00:00'), NULL);

SELECT * FROM Access_Log ORDER BY log_id DESC LIMIT 3;


-- ---------------------------------------------------------------------
-- UC15 : Send a book to the conservation lab.  The book must be marked
--        unavailable AND every future booking of it cancelled - in one
--        transaction.  (TRANSACTION + exception handler)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_send_for_preservation(IN p_book_id INT)
BEGIN
    DECLARE v_title     VARCHAR(200);
    DECLARE v_cancelled INT;
    DECLARE v_msg       VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        ROLLBACK;
        SELECT CONCAT('FAILED (rolled back): ', v_msg) AS result;
    END;

    SELECT title INTO v_title FROM Book WHERE book_id = p_book_id;
    IF v_title IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book not found';
    END IF;

    START TRANSACTION;
        UPDATE Book SET is_available = FALSE WHERE book_id = p_book_id;

        UPDATE Reservation SET status = 'Cancelled'
        WHERE book_id = p_book_id AND status = 'Booked' AND res_date >= CURDATE();
        SET v_cancelled = ROW_COUNT();
    COMMIT;

    SELECT CONCAT('"', v_title, '" sent for preservation. ',
                  v_cancelled, ' future booking(s) cancelled.') AS result;
END $$
DELIMITER ;

-- Book 2 (Hamlet) is reserved by Arjun; send it to the lab
CALL sp_send_for_preservation(2);
SELECT book_id, title, is_available FROM Book WHERE book_id = 2;
SELECT reservation_id, reader_id, book_id, status FROM Reservation WHERE book_id = 2;


-- ---------------------------------------------------------------------
-- UC16 : The conservator returns the book from the lab and records the
--        treatment.  Only a Conservator may do this.  The new condition is
--        copied to the Book table automatically by trigger UC8.
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_return_from_preservation(
    IN p_book_id      INT,
    IN p_staff_id     INT,
    IN p_treatment    VARCHAR(100),
    IN p_condition    VARCHAR(20),
    IN p_months_valid INT
)
BEGIN
    DECLARE v_role VARCHAR(30);
    DECLARE v_msg  VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        SELECT CONCAT('FAILED: ', v_msg) AS result;
    END;

    SELECT role INTO v_role FROM Staff WHERE staff_id = p_staff_id;

    IF v_role IS NULL OR v_role <> 'Conservator' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only a Conservator can record a treatment';
    END IF;
    IF p_months_valid <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Next check must be at least 1 month away';
    END IF;

    INSERT INTO Preservation_Record
        (book_id, staff_id, treatment_date, treatment_type, condition_after, next_check_date)
    VALUES
        (p_book_id, p_staff_id, CURDATE(), p_treatment, p_condition,
         DATE_ADD(CURDATE(), INTERVAL p_months_valid MONTH));

    SELECT CONCAT('Treatment recorded. Book #', p_book_id, ' condition is now ', p_condition) AS result;
END $$
DELIMITER ;

CALL sp_return_from_preservation(2, 1, 'Deacidification', 'Good', 12);   -- staff 1 is a Librarian -> refused
CALL sp_return_from_preservation(2, 3, 'Deacidification', 'Good', 12);   -- success
SELECT book_id, title, book_condition, is_available FROM Book WHERE book_id = 2;


-- ---------------------------------------------------------------------
-- UC17 : The librarian changes a reader's membership status.  If the
--        reader is suspended, trigger UC9 cancels their future bookings.
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_change_reader_status(IN p_reader_id INT, IN p_status VARCHAR(20))
BEGIN
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        SELECT CONCAT('FAILED: ', v_msg) AS result;
    END;

    IF p_status NOT IN ('Active', 'Suspended', 'Expired') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Status must be Active, Suspended or Expired';
    END IF;

    UPDATE Reader SET status = p_status WHERE reader_id = p_reader_id;

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reader not found or status unchanged';
    END IF;

    SELECT CONCAT('Reader #', p_reader_id, ' is now ', p_status) AS result;
END $$
DELIMITER ;

SELECT reservation_id, reader_id, status FROM Reservation WHERE reader_id = 7;   -- before
CALL sp_change_reader_status(7, 'Suspended');
SELECT reservation_id, reader_id, status FROM Reservation WHERE reader_id = 7;   -- after
CALL sp_change_reader_status(7, 'Banned');                                       -- invalid
CALL sp_change_reader_status(7, 'Active');                                       -- restore


-- #####################################################################
--  PART D : CURSORS
-- #####################################################################

-- ---------------------------------------------------------------------
-- UC18 : Produce a preservation report: go through every book one by one
--        and label it OVERDUE / DUE SOON (30 days) / OK / NEVER CHECKED.
--        (CURSOR + LOOP + CASE + temporary table)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_preservation_due_report()
BEGIN
    DECLARE v_done  INT DEFAULT 0;
    DECLARE v_id    INT;
    DECLARE v_title VARCHAR(200);
    DECLARE v_next  DATE;
    DECLARE v_days  INT;
    DECLARE v_label VARCHAR(20);

    DECLARE book_cursor CURSOR FOR
        SELECT b.book_id, b.title, MAX(p.next_check_date)
        FROM Book b
        LEFT JOIN Preservation_Record p ON p.book_id = b.book_id
        GROUP BY b.book_id, b.title;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DROP TEMPORARY TABLE IF EXISTS tmp_preservation_report;
    CREATE TEMPORARY TABLE tmp_preservation_report (
        book_id INT, title VARCHAR(200), next_check DATE, days_left INT, label VARCHAR(20)
    );

    OPEN book_cursor;
    read_loop: LOOP
        FETCH book_cursor INTO v_id, v_title, v_next;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        SET v_days = DATEDIFF(v_next, CURDATE());

        SET v_label = CASE
                          WHEN v_next IS NULL THEN 'NEVER CHECKED'
                          WHEN v_days < 0     THEN 'OVERDUE'
                          WHEN v_days <= 30   THEN 'DUE SOON'
                          ELSE 'OK'
                      END;

        INSERT INTO tmp_preservation_report VALUES (v_id, v_title, v_next, v_days, v_label);
    END LOOP;
    CLOSE book_cursor;

    SELECT * FROM tmp_preservation_report
    ORDER BY FIELD(label, 'OVERDUE', 'DUE SOON', 'NEVER CHECKED', 'OK'), days_left;

    SELECT label, COUNT(*) AS books FROM tmp_preservation_report GROUP BY label;
END $$
DELIMITER ;

CALL sp_preservation_due_report();


-- ---------------------------------------------------------------------
-- UC19 : Memberships are valid for one year.  Go through every Active
--        reader registered more than a year ago and mark them Expired,
--        then report how many were expired.  (CURSOR + WHILE loop)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_expire_memberships()
BEGIN
    DECLARE v_done    INT DEFAULT 0;
    DECLARE v_id      INT;
    DECLARE v_name    VARCHAR(100);
    DECLARE v_total   INT DEFAULT 0;
    DECLARE v_names   VARCHAR(1000) DEFAULT '';

    DECLARE reader_cursor CURSOR FOR
        SELECT reader_id, reader_name FROM Reader
        WHERE status = 'Active' AND reg_date < DATE_SUB(CURDATE(), INTERVAL 1 YEAR);

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    OPEN reader_cursor;
    FETCH reader_cursor INTO v_id, v_name;
    WHILE v_done = 0 DO
        UPDATE Reader SET status = 'Expired' WHERE reader_id = v_id;
        SET v_total = v_total + 1;
        SET v_names = CONCAT(v_names, IF(v_names = '', '', ', '), v_name);
        FETCH reader_cursor INTO v_id, v_name;
    END WHILE;
    CLOSE reader_cursor;

    SELECT v_total AS memberships_expired,
           IF(v_total = 0, '-', v_names) AS readers;
END $$
DELIMITER ;

SELECT reader_id, reader_name, reg_date, status FROM Reader;   -- before
CALL sp_expire_memberships();
SELECT reader_id, reader_name, reg_date, status FROM Reader;   -- after


-- ---------------------------------------------------------------------
-- UC20 : Monthly desk-usage report: for each reading desk count visits and
--        total reading hours in a given month, and rate its usage.
--        (Parameterised CURSOR + LOOP + IF)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE sp_desk_usage_report(IN p_month INT, IN p_year INT)
BEGIN
    DECLARE v_done   INT DEFAULT 0;
    DECLARE v_desk   INT;
    DECLARE v_code   VARCHAR(10);
    DECLARE v_visits INT;
    DECLARE v_hours  DECIMAL(6,2);
    DECLARE v_rating VARCHAR(10);

    DECLARE desk_cursor CURSOR FOR SELECT desk_id, desk_code FROM Reading_Desk;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DROP TEMPORARY TABLE IF EXISTS tmp_desk_usage;
    CREATE TEMPORARY TABLE tmp_desk_usage (
        desk_code VARCHAR(10), visits INT, reading_hours DECIMAL(6,2), usage_rating VARCHAR(10)
    );

    OPEN desk_cursor;
    desk_loop: LOOP
        FETCH desk_cursor INTO v_desk, v_code;
        IF v_done = 1 THEN LEAVE desk_loop; END IF;

        SELECT COUNT(*), IFNULL(SUM(TIMESTAMPDIFF(MINUTE, a.time_in, a.time_out)) / 60, 0)
          INTO v_visits, v_hours
        FROM Access_Log a
        JOIN Reservation r ON r.reservation_id = a.reservation_id
        WHERE r.desk_id = v_desk
          AND MONTH(a.time_in) = p_month
          AND YEAR(a.time_in)  = p_year;

        IF v_visits >= 3 THEN
            SET v_rating = 'High';
        ELSEIF v_visits >= 1 THEN
            SET v_rating = 'Medium';
        ELSE
            SET v_rating = 'Unused';
        END IF;

        INSERT INTO tmp_desk_usage VALUES (v_code, v_visits, v_hours, v_rating);
    END LOOP;
    CLOSE desk_cursor;

    SELECT * FROM tmp_desk_usage ORDER BY visits DESC;
END $$
DELIMITER ;

CALL sp_desk_usage_report(11, 2026);


-- #####################################################################
--  PART E : VIEWS AND REPORT QUERIES
-- #####################################################################

-- ---------------------------------------------------------------------
-- UC21 : A public catalogue that joins books, categories, authors and
--        preservation status in one place, plus a keyword search on it.
--        (VIEW + JOIN + stored procedure with IN parameter)
-- ---------------------------------------------------------------------
CREATE VIEW vw_book_catalogue AS
SELECT b.book_id,
       b.title,
       c.category_name,
       fn_book_authors(b.book_id)        AS authors,
       b.publication_year,
       b.language,
       b.shelf_location,
       b.book_condition,
       b.rarity_level,
       IF(b.is_available, 'Available', 'Not Available') AS availability,
       fn_days_to_next_check(b.book_id)  AS days_to_next_check
FROM Book b
JOIN Category c ON c.category_id = b.category_id;

SELECT * FROM vw_book_catalogue;

DELIMITER $$
CREATE PROCEDURE sp_search_books(IN p_keyword VARCHAR(100))
BEGIN
    SELECT book_id, title, category_name, authors, publication_year, availability
    FROM vw_book_catalogue
    WHERE title         LIKE CONCAT('%', p_keyword, '%')
       OR authors       LIKE CONCAT('%', p_keyword, '%')
       OR category_name LIKE CONCAT('%', p_keyword, '%');
END $$
DELIMITER ;

CALL sp_search_books('Tagore');
CALL sp_search_books('Map');


-- ---------------------------------------------------------------------
-- UC22 : Management reports (JOIN, GROUP BY, HAVING, subqueries)
-- ---------------------------------------------------------------------

-- (a) Reader activity view: visits, hours, level
CREATE VIEW vw_reader_activity AS
SELECT r.reader_id, r.reader_name, r.institution, r.status,
       COUNT(a.log_id) AS visits,
       ROUND(IFNULL(SUM(TIMESTAMPDIFF(MINUTE, a.time_in, a.time_out)), 0) / 60, 2) AS reading_hours,
       fn_reader_level(r.reader_id) AS membership_level
FROM Reader r
LEFT JOIN Access_Log a ON a.reader_id = r.reader_id
GROUP BY r.reader_id, r.reader_name, r.institution, r.status;

SELECT * FROM vw_reader_activity ORDER BY visits DESC;

-- (b) Most viewed rare books
SELECT b.title, COUNT(a.log_id) AS times_viewed
FROM Book b
JOIN Access_Log a ON a.book_id = b.book_id
GROUP BY b.book_id, b.title
ORDER BY times_viewed DESC
LIMIT 5;

-- (c) Category-wise collection value (only categories worth > 50 lakh)
SELECT c.category_name, COUNT(b.book_id) AS books, SUM(b.estimated_value) AS total_value
FROM Category c
JOIN Book b ON b.category_id = c.category_id
GROUP BY c.category_name
HAVING SUM(b.estimated_value) > 5000000
ORDER BY total_value DESC;

-- (d) Readers who registered but never visited (NOT EXISTS subquery)
SELECT reader_id, reader_name, institution
FROM Reader r
WHERE NOT EXISTS (SELECT 1 FROM Access_Log a WHERE a.reader_id = r.reader_id);

-- (e) Books worth more than the average of their own category (correlated subquery)
SELECT b.title, c.category_name, b.estimated_value
FROM Book b
JOIN Category c ON c.category_id = b.category_id
WHERE b.estimated_value > (SELECT AVG(b2.estimated_value) FROM Book b2
                           WHERE b2.category_id = b.category_id);

-- (f) Conservator workload
SELECT s.staff_name, COUNT(p.record_id) AS treatments_done
FROM Staff s
LEFT JOIN Preservation_Record p ON p.staff_id = s.staff_id
WHERE s.role = 'Conservator'
GROUP BY s.staff_id, s.staff_name;

-- Final audit trail produced by all the triggers
SELECT * FROM Audit_Log ORDER BY audit_id;
