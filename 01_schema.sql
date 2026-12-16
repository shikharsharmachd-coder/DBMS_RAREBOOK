-- =====================================================================
--  Library Rare Book Archive & Reading Desk System
--  File 01 : DATABASE SCHEMA (tables, keys, constraints)
--  DBMS    : MySQL 8.0
-- =====================================================================
--  Run order: 01_schema.sql -> 02_sample_data.sql -> 03_use_cases.sql
-- =====================================================================

DROP DATABASE IF EXISTS rare_book_archive;
CREATE DATABASE rare_book_archive;
USE rare_book_archive;

-- ---------------------------------------------------------------------
-- 1. CATEGORY : type of rare item (Manuscript, First Edition, ...)
-- ---------------------------------------------------------------------
CREATE TABLE Category (
    category_id   INT AUTO_INCREMENT PRIMARY KEY,
    category_name VARCHAR(50)  NOT NULL UNIQUE,
    description   VARCHAR(200)
);

-- ---------------------------------------------------------------------
-- 2. AUTHOR
-- ---------------------------------------------------------------------
CREATE TABLE Author (
    author_id   INT AUTO_INCREMENT PRIMARY KEY,
    author_name VARCHAR(100) NOT NULL,
    nationality VARCHAR(50),
    birth_year  INT,
    death_year  INT,
    CONSTRAINT chk_author_years CHECK (death_year IS NULL OR death_year >= birth_year)
);

-- ---------------------------------------------------------------------
-- 3. BOOK : one row per physical rare book / manuscript
-- ---------------------------------------------------------------------
CREATE TABLE Book (
    book_id          INT AUTO_INCREMENT PRIMARY KEY,
    title            VARCHAR(200) NOT NULL,
    category_id      INT NOT NULL,
    publication_year INT,
    language         VARCHAR(30) DEFAULT 'English',
    shelf_location   VARCHAR(20) NOT NULL UNIQUE,
    book_condition   ENUM('Excellent','Good','Fair','Poor') NOT NULL DEFAULT 'Good',
    rarity_level     ENUM('Rare','Very Rare','Unique') NOT NULL DEFAULT 'Rare',
    estimated_value  DECIMAL(12,2) CHECK (estimated_value >= 0),
    is_available     BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_book_category FOREIGN KEY (category_id)
        REFERENCES Category(category_id)
);

-- ---------------------------------------------------------------------
-- 4. BOOK_AUTHOR : resolves the MANY-TO-MANY Book <-> Author relationship
-- ---------------------------------------------------------------------
CREATE TABLE Book_Author (
    book_id   INT,
    author_id INT,
    PRIMARY KEY (book_id, author_id),
    CONSTRAINT fk_ba_book   FOREIGN KEY (book_id)   REFERENCES Book(book_id)   ON DELETE CASCADE,
    CONSTRAINT fk_ba_author FOREIGN KEY (author_id) REFERENCES Author(author_id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------
-- 5. STAFF : librarians and conservators
-- ---------------------------------------------------------------------
CREATE TABLE Staff (
    staff_id   INT AUTO_INCREMENT PRIMARY KEY,
    staff_name VARCHAR(100) NOT NULL,
    role       ENUM('Librarian','Conservator','Desk Supervisor') NOT NULL,
    email      VARCHAR(100) NOT NULL UNIQUE,
    phone      VARCHAR(15)
);

-- ---------------------------------------------------------------------
-- 6. PRESERVATION_RECORD : history of conservation work on each book
-- ---------------------------------------------------------------------
CREATE TABLE Preservation_Record (
    record_id        INT AUTO_INCREMENT PRIMARY KEY,
    book_id          INT NOT NULL,
    staff_id         INT NOT NULL,
    treatment_date   DATE NOT NULL,
    treatment_type   VARCHAR(100) NOT NULL,
    condition_after  ENUM('Excellent','Good','Fair','Poor') NOT NULL,
    next_check_date  DATE NOT NULL,
    remarks          VARCHAR(200),
    CONSTRAINT fk_pr_book  FOREIGN KEY (book_id)  REFERENCES Book(book_id),
    CONSTRAINT fk_pr_staff FOREIGN KEY (staff_id) REFERENCES Staff(staff_id),
    CONSTRAINT chk_pr_dates CHECK (next_check_date > treatment_date)
);

-- ---------------------------------------------------------------------
-- 7. READER : registered researchers / visitors
-- ---------------------------------------------------------------------
CREATE TABLE Reader (
    reader_id     INT AUTO_INCREMENT PRIMARY KEY,
    reader_name   VARCHAR(100) NOT NULL,
    email         VARCHAR(100) NOT NULL UNIQUE,
    phone         VARCHAR(15),
    institution   VARCHAR(100),
    id_proof_no   VARCHAR(30) NOT NULL UNIQUE,
    reg_date      DATE NOT NULL,
    status        ENUM('Active','Suspended','Expired') NOT NULL DEFAULT 'Active'
);

-- ---------------------------------------------------------------------
-- 8. READING_DESK : physical desks in the reading room
-- ---------------------------------------------------------------------
CREATE TABLE Reading_Desk (
    desk_id       INT AUTO_INCREMENT PRIMARY KEY,
    desk_code     VARCHAR(10) NOT NULL UNIQUE,
    location      VARCHAR(50) NOT NULL,
    has_magnifier BOOLEAN DEFAULT FALSE,
    is_active     BOOLEAN DEFAULT TRUE
);

-- ---------------------------------------------------------------------
-- 9. RESERVATION : reader books a desk + a book for a time slot
-- ---------------------------------------------------------------------
CREATE TABLE Reservation (
    reservation_id INT AUTO_INCREMENT PRIMARY KEY,
    reader_id      INT NOT NULL,
    book_id        INT NOT NULL,
    desk_id        INT NOT NULL,
    res_date       DATE NOT NULL,
    time_slot      ENUM('Morning','Afternoon','Evening') NOT NULL,
    status         ENUM('Booked','Completed','Cancelled') NOT NULL DEFAULT 'Booked',
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_res_reader FOREIGN KEY (reader_id) REFERENCES Reader(reader_id),
    CONSTRAINT fk_res_book   FOREIGN KEY (book_id)   REFERENCES Book(book_id),
    CONSTRAINT fk_res_desk   FOREIGN KEY (desk_id)   REFERENCES Reading_Desk(desk_id)
);

-- ---------------------------------------------------------------------
-- 10. ACCESS_LOG : every actual visit (who saw which book, when)
-- ---------------------------------------------------------------------
CREATE TABLE Access_Log (
    log_id         INT AUTO_INCREMENT PRIMARY KEY,
    reservation_id INT,
    reader_id      INT NOT NULL,
    book_id        INT NOT NULL,
    time_in        DATETIME NOT NULL,
    time_out       DATETIME,
    remarks        VARCHAR(200),
    CONSTRAINT fk_log_res    FOREIGN KEY (reservation_id) REFERENCES Reservation(reservation_id),
    CONSTRAINT fk_log_reader FOREIGN KEY (reader_id) REFERENCES Reader(reader_id),
    CONSTRAINT fk_log_book   FOREIGN KEY (book_id)   REFERENCES Book(book_id),
    CONSTRAINT chk_log_time  CHECK (time_out IS NULL OR time_out > time_in)
);

-- ---------------------------------------------------------------------
-- 11. AUDIT_LOG : filled automatically by triggers
-- ---------------------------------------------------------------------
CREATE TABLE Audit_Log (
    audit_id    INT AUTO_INCREMENT PRIMARY KEY,
    table_name  VARCHAR(50) NOT NULL,
    action      VARCHAR(20) NOT NULL,
    details     VARCHAR(255),
    action_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

SHOW TABLES;
