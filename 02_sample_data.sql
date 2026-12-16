-- =====================================================================
--  Library Rare Book Archive & Reading Desk System
--  File 02 : SAMPLE DATA
-- =====================================================================
USE rare_book_archive;

-- Categories
INSERT INTO Category (category_name, description) VALUES
('Manuscript',        'Handwritten documents and palm-leaf texts'),
('First Edition',     'First printed edition of a famous work'),
('Incunabula',        'Books printed before 1501'),
('Map & Atlas',       'Historic maps, atlases and charts'),
('Signed Copy',       'Copies signed by the author'),
('Religious Text',    'Historic scriptures and commentaries');

-- Authors
INSERT INTO Author (author_name, nationality, birth_year, death_year) VALUES
('Rabindranath Tagore', 'Indian',  1861, 1941),
('William Shakespeare', 'English', 1564, 1616),
('Charles Darwin',      'English', 1809, 1882),
('Kalidasa',            'Indian',  NULL, NULL),
('Isaac Newton',        'English', 1643, 1727),
('Jane Austen',         'English', 1775, 1817),
('Munshi Premchand',    'Indian',  1880, 1936),
('Gerardus Mercator',   'Flemish', 1512, 1594),
('Edmond Halley',       'English', 1656, 1742),
('Unknown Scribe',      NULL,      NULL, NULL);

-- Books
INSERT INTO Book (title, category_id, publication_year, language, shelf_location, book_condition, rarity_level, estimated_value, is_available) VALUES
('Gitanjali (Signed)',                    5, 1912, 'Bengali',  'RB-A01', 'Good',      'Very Rare', 2500000.00, TRUE),
('Hamlet - Second Quarto',                2, 1604, 'English',  'RB-A02', 'Fair',      'Unique',    9000000.00, TRUE),
('On the Origin of Species',              2, 1859, 'English',  'RB-A03', 'Excellent', 'Very Rare', 4500000.00, TRUE),
('Abhijnanasakuntalam Palm-Leaf',         1, 1650, 'Sanskrit', 'RB-B01', 'Poor',      'Unique',    3000000.00, FALSE),
('Philosophiae Naturalis Principia',      2, 1687, 'Latin',    'RB-B02', 'Good',      'Unique',    8000000.00, TRUE),
('Pride and Prejudice',                   2, 1813, 'English',  'RB-B03', 'Good',      'Rare',      1200000.00, TRUE),
('Godaan (Signed)',                       5, 1936, 'Hindi',    'RB-C01', 'Excellent', 'Very Rare',  800000.00, TRUE),
('Mercator World Atlas',                  4, 1595, 'Latin',    'RB-C02', 'Fair',      'Unique',    6000000.00, TRUE),
('Halley Comet Chart',                    4, 1705, 'English',  'RB-C03', 'Good',      'Very Rare', 1500000.00, TRUE),
('Bhagavad Gita Commentary Manuscript',   6, 1720, 'Sanskrit', 'RB-D01', 'Fair',      'Unique',    2200000.00, TRUE),
('Latin Psalter',                         3, 1480, 'Latin',    'RB-D02', 'Poor',      'Unique',    7500000.00, FALSE),
('Gora - First Edition',                  2, 1910, 'Bengali',  'RB-D03', 'Good',      'Rare',       600000.00, TRUE);

-- Book <-> Author (many-to-many)
INSERT INTO Book_Author (book_id, author_id) VALUES
(1,1),(2,2),(3,3),(4,4),(5,5),(6,6),(7,7),(8,8),(9,9),(9,5),(10,10),(11,10),(12,1);

-- Staff
INSERT INTO Staff (staff_name, role, email, phone) VALUES
('Meena Kapoor',  'Librarian',       'meena.k@archive.org',  '9876500001'),
('Rahul Verma',   'Conservator',     'rahul.v@archive.org',  '9876500002'),
('Sunita Rao',    'Conservator',     'sunita.r@archive.org', '9876500003'),
('Amit Joshi',    'Desk Supervisor', 'amit.j@archive.org',   '9876500004'),
('Priya Nair',    'Librarian',       'priya.n@archive.org',  '9876500005');

-- Preservation records (some next_check_dates are already past = overdue)
INSERT INTO Preservation_Record (book_id, staff_id, treatment_date, treatment_type, condition_after, next_check_date, remarks) VALUES
(1,  2, '2025-06-10', 'Dust cleaning & re-binding',      'Good',      '2026-06-10', 'Spine repaired'),
(2,  3, '2025-09-01', 'Deacidification',                 'Fair',      '2026-03-01', 'Pages brittle'),
(3,  2, '2026-01-15', 'Humidity-controlled storage',     'Excellent', '2027-01-15', NULL),
(4,  3, '2025-11-20', 'Palm-leaf oil treatment',         'Poor',      '2026-05-20', 'Leaves cracking'),
(5,  2, '2026-04-05', 'Leather cover conditioning',      'Good',      '2027-04-05', NULL),
(8,  3, '2025-12-01', 'Map flattening & encapsulation',  'Fair',      '2026-09-01', 'Colour fading'),
(10, 2, '2026-02-18', 'Fumigation',                      'Fair',      '2026-11-18', 'Insect damage stopped'),
(11, 3, '2025-08-12', 'Page-by-page repair',             'Poor',      '2026-02-12', 'Needs digitisation'),
(6,  2, '2026-07-01', 'Surface cleaning',                'Good',      '2027-07-01', NULL),
(9,  3, '2026-05-22', 'Encapsulation',                   'Good',      '2027-05-22', NULL);

-- Readers
INSERT INTO Reader (reader_name, email, phone, institution, id_proof_no, reg_date, status) VALUES
('Aditya Sharma',  'aditya.s@chitkara.edu.in', '9810000001', 'Chitkara University',   'AADH-1001', '2026-01-10', 'Active'),
('Shikhar Sharma', 'shikhar.s@chitkara.edu.in','9810000002', 'Chitkara University',   'AADH-1002', '2026-01-12', 'Active'),
('Arjun Sheoran',  'arjun.s@chitkara.edu.in',  '9810000003', 'Chitkara University',   'AADH-1003', '2026-02-01', 'Active'),
('Neha Gupta',     'neha.g@du.ac.in',          '9810000004', 'Delhi University',      'AADH-1004', '2025-03-15', 'Active'),
('Rohan Mehta',    'rohan.m@pu.ac.in',         '9810000005', 'Panjab University',     'AADH-1005', '2025-07-20', 'Suspended'),
('Kavya Iyer',     'kavya.i@iisc.ac.in',       '9810000006', 'IISc Bangalore',        'AADH-1006', '2024-11-05', 'Expired'),
('Vikram Singh',   'vikram.s@jnu.ac.in',       '9810000007', 'JNU',                   'AADH-1007', '2026-05-18', 'Active'),
('Ananya Das',     'ananya.d@ju.ac.in',        '9810000008', 'Jadavpur University',   'AADH-1008', '2026-08-30', 'Active');

-- Reading desks
INSERT INTO Reading_Desk (desk_code, location, has_magnifier, is_active) VALUES
('D-01', 'Main Hall - Window', TRUE,  TRUE),
('D-02', 'Main Hall - Centre', FALSE, TRUE),
('D-03', 'Main Hall - Centre', TRUE,  TRUE),
('D-04', 'Quiet Room',         TRUE,  TRUE),
('D-05', 'Quiet Room',         FALSE, FALSE);   -- under maintenance

-- Past reservations (Completed / Cancelled)
INSERT INTO Reservation (reader_id, book_id, desk_id, res_date, time_slot, status) VALUES
(1, 1, 1, '2026-10-05', 'Morning',   'Completed'),
(2, 3, 2, '2026-10-05', 'Afternoon', 'Completed'),
(3, 5, 3, '2026-10-12', 'Morning',   'Completed'),
(4, 2, 4, '2026-10-20', 'Evening',   'Completed'),
(1, 7, 1, '2026-11-02', 'Morning',   'Completed'),
(2, 1, 3, '2026-11-09', 'Afternoon', 'Completed'),
(7, 8, 4, '2026-11-15', 'Morning',   'Cancelled'),
(8, 9, 2, '2026-11-22', 'Evening',   'Completed'),
(1, 3, 1, '2026-11-28', 'Afternoon', 'Completed'),
(4, 6, 2, '2026-11-30', 'Morning',   'Completed');

-- Access log for completed visits
INSERT INTO Access_Log (reservation_id, reader_id, book_id, time_in, time_out, remarks) VALUES
(1,  1, 1, '2026-10-05 09:30:00', '2026-10-05 11:45:00', 'Studied signature page'),
(2,  2, 3, '2026-10-05 14:00:00', '2026-10-05 16:30:00', NULL),
(3,  3, 5, '2026-10-12 10:00:00', '2026-10-12 12:15:00', 'Photographed with permission'),
(4,  4, 2, '2026-10-20 17:00:00', '2026-10-20 18:30:00', NULL),
(5,  1, 7, '2026-11-02 09:15:00', '2026-11-02 10:40:00', NULL),
(6,  2, 1, '2026-11-09 14:10:00', '2026-11-09 15:55:00', NULL),
(8,  8, 9, '2026-11-22 17:05:00', '2026-11-22 18:50:00', NULL),
(9,  1, 3, '2026-11-28 14:00:00', '2026-11-28 16:00:00', NULL),
(10, 4, 6, '2026-11-30 09:30:00', '2026-11-30 11:00:00', NULL);

SELECT 'Category' AS table_name, COUNT(*) AS total_rows FROM Category
UNION ALL SELECT 'Author', COUNT(*) FROM Author
UNION ALL SELECT 'Book', COUNT(*) FROM Book
UNION ALL SELECT 'Book_Author', COUNT(*) FROM Book_Author
UNION ALL SELECT 'Staff', COUNT(*) FROM Staff
UNION ALL SELECT 'Preservation_Record', COUNT(*) FROM Preservation_Record
UNION ALL SELECT 'Reader', COUNT(*) FROM Reader
UNION ALL SELECT 'Reading_Desk', COUNT(*) FROM Reading_Desk
UNION ALL SELECT 'Reservation', COUNT(*) FROM Reservation
UNION ALL SELECT 'Access_Log', COUNT(*) FROM Access_Log;
