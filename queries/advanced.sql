DROP TRIGGER IF EXISTS stock_inventory_update; -- Old version, must be removed so stock isn't adjusted twice
DROP TRIGGER IF EXISTS stock_update_on_insert;
DROP TRIGGER IF EXISTS stock_update_on_update;
DROP TRIGGER IF EXISTS stock_update_on_delete;

DELIMITER $$

-- Trigger 1: a new row in ItemOrder (sale or return)
CREATE TRIGGER stock_update_on_insert
AFTER INSERT ON ItemOrder
FOR EACH ROW
BEGIN
    IF LEFT(NEW.InvoiceID, 1) = 'C' THEN
        -- Return
        IF NEW.Quantity >= 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Return invoice quantity must be negative';
        END IF;

        -- The item must exist in the original invoice ('C536365' -> '536365')
        IF NOT EXISTS (
            SELECT 1 FROM ItemOrder
            WHERE InvoiceID = SUBSTRING(NEW.InvoiceID, 2)
              AND StockCode = NEW.StockCode
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'This item is not in the original invoice';
        END IF;

        -- Returned quantity can't be more than the quantity bought
        IF ABS(NEW.Quantity) > (
            SELECT Quantity FROM ItemOrder
            WHERE InvoiceID = SUBSTRING(NEW.InvoiceID, 2)
              AND StockCode = NEW.StockCode
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Return quantity exceeds the quantity bought';
        END IF;
    ELSE
        -- Sale
        IF NEW.Quantity <= 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Sales invoice quantity must be positive';
        END IF;
    END IF;

    -- Sale (+) reduces stock, return (-) adds stock back
    UPDATE Items
    SET StockAvailable = StockAvailable - NEW.Quantity
    WHERE StockCode = NEW.StockCode
      AND StockAvailable - NEW.Quantity >= 0;

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient stock for this order';
    END IF;
END $$


-- Trigger 2: an existing row in ItemOrder is changed (used when a return is merged)
CREATE TRIGGER stock_update_on_update
AFTER UPDATE ON ItemOrder
FOR EACH ROW
BEGIN
    IF OLD.InvoiceID != NEW.InvoiceID OR OLD.StockCode != NEW.StockCode THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'InvoiceID and StockCode of an order line cannot be changed';
    END IF;

    IF LEFT(NEW.InvoiceID, 1) != 'C' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Sales records cannot be edited. Record a return (C invoice) instead';
    END IF;

    IF NEW.Quantity >= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Return invoice quantity must be negative';
    END IF;

    -- NEW.Quantity is the merged total, e.g. -1 (old) - 2 (new return) = -3
    IF ABS(NEW.Quantity) > (
        SELECT Quantity FROM ItemOrder
        WHERE InvoiceID = SUBSTRING(NEW.InvoiceID, 2)
          AND StockCode = NEW.StockCode
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Return quantity exceeds the quantity bought';
    END IF;

    -- Only the difference goes back to stock: -3 - (-1) = -2 -> stock + 2
    IF NEW.Quantity != OLD.Quantity THEN
        UPDATE Items
        SET StockAvailable = StockAvailable - (NEW.Quantity - OLD.Quantity)
        WHERE StockCode = NEW.StockCode
          AND StockAvailable - (NEW.Quantity - OLD.Quantity) >= 0;

        IF ROW_COUNT() = 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Insufficient stock for this change';
        END IF;
    END IF;
END $$


-- Trigger 3: a row in ItemOrder is deleted (only allowed for return rows, e.g. to fix a wrong return)
CREATE TRIGGER stock_update_on_delete
AFTER DELETE ON ItemOrder
FOR EACH ROW
BEGIN
    IF LEFT(OLD.InvoiceID, 1) != 'C' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Sales records cannot be deleted. Record a return (C invoice) instead';
    END IF;

    -- Cancelling a return (Quantity -3) takes the 3 units back out of stock
    UPDATE Items
    SET StockAvailable = StockAvailable + OLD.Quantity
    WHERE StockCode = OLD.StockCode
      AND StockAvailable + OLD.Quantity >= 0;

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient stock to cancel this return';
    END IF;
END $$

DELIMITER ;

-- Check that the 3 triggers exist (and the old one is gone)
SHOW TRIGGERS WHERE `Table` = 'ItemOrder';


START TRANSACTION;

-- 0. Stock before 
SELECT StockCode, CurrentPrice, StockAvailable FROM Items WHERE StockCode = '21755';

-- 1. Sale: new invoice 999999, buy 5 units -> stock - 5 (Trigger 1)
INSERT INTO Invoices(InvoiceID, InvoiceDate, CustomerID)
VALUES ('999999', NOW(), '13085');

INSERT INTO ItemOrder(InvoiceID, StockCode, Quantity, BoughtPrice)
VALUES ('999999', '21755', 5, 5.95); -- BoughtPrice = CurrentPrice of 21755 shown in step 0

SELECT StockCode, StockAvailable FROM Items WHERE StockCode = '21755'; -- 12330

-- 2. First return: 1 unit -> new C invoice + new return row -> stock + 1 (Trigger 1)
INSERT INTO Invoices(InvoiceID, InvoiceDate, CustomerID)
VALUES ('C999999', NOW(), '13085');

INSERT INTO ItemOrder(InvoiceID, StockCode, Quantity, BoughtPrice)
VALUES ('C999999', '21755', -1, 5.95);

SELECT StockCode, StockAvailable FROM Items WHERE StockCode = '21755'; -- 13044

-- 3. Second return: 2 more units -> merged into the same row, -1 becomes -3 -> stock + 2 (Trigger 2)
UPDATE ItemOrder
SET Quantity = Quantity - 2
WHERE InvoiceID = 'C999999' AND StockCode = '21755';

SELECT StockCode, StockAvailable FROM Items WHERE StockCode = '21755'; -- 13046
SELECT * FROM ItemOrder WHERE InvoiceID LIKE '%999999';

-- 4. Validation tests: run ONE BY ONE (Ctrl+Enter). Each one MUST show an error,
--    and StockAvailable must stay 13046.

-- 4a. Return more than bought: 3 already returned + 3 = 6 > 5 -> 'Return quantity exceeds the quantity bought'
UPDATE ItemOrder SET Quantity = Quantity - 3
WHERE InvoiceID = 'C999999' AND StockCode = '21755';

-- 4b. Edit the original sale -> 'Sales records cannot be edited...'
UPDATE ItemOrder SET Quantity = 1
WHERE InvoiceID = '999999' AND StockCode = '21755';

-- 4c. Delete the original sale -> 'Sales records cannot be deleted...'
DELETE FROM ItemOrder
WHERE InvoiceID = '999999' AND StockCode = '21755';

-- 4d. Return an item that was never bought in that invoice -> 'This item is not in the original invoice'
INSERT INTO ItemOrder(InvoiceID, StockCode, Quantity, BoughtPrice)
VALUES ('C999999', '85123A', -1, 1.00);

-- 4e. Buy more than the stock -> 'Insufficient stock for this order'
INSERT INTO ItemOrder(InvoiceID, StockCode, Quantity, BoughtPrice)
VALUES ('999999', '85123A', 99999999, 1.00);

SELECT StockCode, StockAvailable FROM Items WHERE StockCode = '21755'; -- still 13046

-- 5. Cancel the return row -> stock - 3, back to the value after the sale (Trigger 3)
DELETE FROM ItemOrder
WHERE InvoiceID = 'C999999' AND StockCode = '21755';

SELECT StockCode, StockAvailable FROM Items WHERE StockCode = '21755'; -- 13043

-- ROLLBACK; -- Run this after the demo so the demo data is removed

-- A procedure
DROP PROCEDURE IF EXISTS GetCustomerInvoiceHistory;
DELIMITER $$
CREATE PROCEDURE GetCustomerInvoiceHistory(IN p_CustomerID CHAR(5))
BEGIN
    SELECT
        t1.InvoiceID,
        t1.InvoiceDate,
        SUM(t2.Quantity * t2.BoughtPrice) AS `Net Total`
    FROM Invoices AS t1
    JOIN ItemOrder AS t2 ON t2.InvoiceID = t1.InvoiceID
    WHERE t1.CustomerID = p_CustomerID
    GROUP BY t1.InvoiceID, t1.InvoiceDate
    ORDER BY t1.InvoiceDate, t1.InvoiceID;
END $$
DELIMITER ;
CALL GetCustomerInvoiceHistory('13085'); -- Example CustomerID