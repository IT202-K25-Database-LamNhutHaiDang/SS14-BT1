-- PHẦN 1: KHỞI TẠO DATABASE

DROP DATABASE IF EXISTS RikkeiClinicDB;
CREATE DATABASE RikkeiClinicDB;

USE RikkeiClinicDB;

-- PHẦN 2: TẠO CẤU TRÚC BẢNG

CREATE TABLE Patients (
    patient_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    phone VARCHAR(15) UNIQUE NOT NULL,
    date_of_birth DATE
);

CREATE TABLE Patient_Invoices (
    patient_id INT PRIMARY KEY,
    total_due DECIMAL(18,2) NOT NULL DEFAULT 0,
    last_updated DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id)
        REFERENCES Patients(patient_id)
);

CREATE TABLE Wallets (
    patient_id INT PRIMARY KEY,
    balance DECIMAL(18,2) NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'Active',
    FOREIGN KEY (patient_id)
        REFERENCES Patients(patient_id)
);

-- PHẦN 3: DỮ LIỆU MẪU

INSERT INTO Patients VALUES
(1, 'Nguyen Van An', '0901111222', '1990-05-15'),
(2, 'Tran Thi Binh', '0912222333', '1985-08-20');

INSERT INTO Patient_Invoices(patient_id, total_due) VALUES
(1, 1500000.00),
(2, 500000.00);

INSERT INTO Wallets(patient_id, balance, status) VALUES
(1, 500000.00, 'Active'),
(2, 300000.00, 'Active');

-- PHẦN 4: STORED PROCEDURE BỊ LỖI
-- Không sử dụng Transaction

DELIMITER //

CREATE PROCEDURE PayHospitalFee(
    IN p_patient_id INT,
    IN p_amount DECIMAL(18,2)
)
BEGIN

    -- BƯỚC 1:
    -- Trừ tiền trong ví bệnh nhân
    UPDATE Wallets
    SET balance = balance - p_amount
    WHERE patient_id = p_patient_id;

    -- GIẢ LẬP SỰ CỐ HỆ THỐNG
    -- Ví dụ: cúp điện, rớt mạng, crash server
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Loi: He thong gap su co mang dot ngot!';

    -- BƯỚC 2:
    -- Giảm công nợ viện phí
    -- Lệnh này KHÔNG kịp chạy
    UPDATE Patient_Invoices
    SET total_due = total_due - p_amount
    WHERE patient_id = p_patient_id;

END //

DELIMITER ;


-- PHẦN 5: KIỂM THỬ LỖI

-- Gọi procedure thanh toán
-- Thanh toán 200000 cho bệnh nhân số 1
CALL PayHospitalFee(1, 200000);

-- KIỂM TRA DỮ LIỆU SAU KHI LỖI

-- Kiểm tra số dư ví
SELECT * FROM Wallets;

-- Kiểm tra công nợ
SELECT * FROM Patient_Invoices;

-- PHÂN TÍCH KẾT QUẢ

/*
KẾT QUẢ THỰC TẾ:

1. Wallets.balance:
    500000 -> 300000
    => TIỀN ĐÃ BỊ TRỪ

2. Patient_Invoices.total_due:
    vẫn là 1500000
    => CÔNG NỢ CHƯA GIẢM

=> Dữ liệu bị sai lệch.

VI PHẠM ACID:

Vi phạm tính ATOMICITY.

Atomicity yêu cầu:
Hoặc toàn bộ giao dịch thành công,
hoặc toàn bộ phải rollback.

Trong trường hợp này:
- Trừ tiền thành công
- Giảm nợ thất bại

=> Giao dịch bị thực hiện dang dở.
*/


-- PHẦN 6: XÓA PROCEDURE CŨ

DROP PROCEDURE IF EXISTS PayHospitalFee;

-- PHẦN 7: VIẾT LẠI PROCEDURE AN TOÀN
-- Có Transaction + Rollback

DELIMITER //

CREATE PROCEDURE PayHospitalFee(
    IN p_patient_id INT,
    IN p_amount DECIMAL(18,2)
)
BEGIN

    -- HANDLER:
    -- Nếu có lỗi SQL xảy ra
    -- => rollback toàn bộ transaction
    
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;

        SELECT 
            'Giao dich that bai - Du lieu da rollback'
            AS message;
    END;

    -- BẮT ĐẦU TRANSACTION
    
    START TRANSACTION;

    -- BƯỚC 1:
    -- Trừ tiền ví
    
    UPDATE Wallets
    SET balance = balance - p_amount
    WHERE patient_id = p_patient_id;

    -- GIẢ LẬP SỰ CỐ
    
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Loi: He thong gap su co mang dot ngot!';


    -- BƯỚC 2:
    -- Giảm công nợ
    
    UPDATE Patient_Invoices
    SET total_due = total_due - p_amount
    WHERE patient_id = p_patient_id;


    -- NẾU KHÔNG CÓ LỖI
    -- => COMMIT DỮ LIỆU
    
    COMMIT;

END //

DELIMITER ;


-- PHẦN 8: RESET DỮ LIỆU ĐỂ TEST LẠI

UPDATE Wallets
SET balance = 500000
WHERE patient_id = 1;

UPDATE Patient_Invoices
SET total_due = 1500000
WHERE patient_id = 1;

-- PHẦN 9: KIỂM THỬ PROCEDURE MỚI

CALL PayHospitalFee(1, 200000);

-- KIỂM TRA KẾT QUẢ SAU ROLLBACK

SELECT * FROM Wallets;

SELECT * FROM Patient_Invoices;

-- KẾT QUẢ MONG ĐỢI

/*
Sau khi lỗi xảy ra:

1. Wallets.balance:
    vẫn là 500000

2. Patient_Invoices.total_due:
    vẫn là 1500000

=> Không có dữ liệu nào bị thay đổi.

=> Transaction đã rollback thành công.

KẾT LUẬN:

START TRANSACTION
COMMIT
ROLLBACK

đã giúp đảm bảo tính Atomicity trong ACID.

Hệ thống sẽ tránh được:
- Trừ tiền nhưng chưa giảm nợ
- Sai lệch dữ liệu tài chính
- Mất tiền oan của bệnh nhân
*/