USE kodesdb;

-- Query 1: Price Adjustment Campaign
START TRANSACTION;
SET SQL_SAFE_UPDATES = 0;

INSERT INTO ItemHistory(StockCode, PreviousPrice) -- DateChanged is filled automatically by DEFAULT NOW()
SELECT
    StockCode,
    CurrentPrice
FROM Items
WHERE CurrentPrice < 5.00;
UPDATE Items
SET CurrentPrice = ROUND(CurrentPrice * 1.08, 2)
WHERE CurrentPrice < 5.00;

SET SQL_SAFE_UPDATES = 1; 

SELECT
    t1.StockCode,
    t2.ItemDescription,
    t1.PreviousPrice,
    t2.CurrentPrice,
    t1.DateChanged
FROM ItemHistory t1
INNER JOIN Items t2 ON t1.StockCode = t2.StockCode
ORDER BY t1.DateChanged DESC, t1.StockCode;

-- COMMIT;
-- ROLLBACK;


-- Query 2: Order Cancellation Processing
START TRANSACTION;
INSERT INTO Invoices(`InvoiceID`, `InvoiceDate`, `CustomerID`)
SELECT
    CONCAT('C', `InvoiceID`),
    NOW(),
    `CustomerID` 
FROM Invoices
WHERE `InvoiceID` = '536365';

-- COMMIT;
-- ROLLBACK;

-- Step 2: Choose ONE of the scenarios below (2a OR 2b).
START TRANSACTION;
INSERT INTO ItemOrder(`InvoiceID`, `StockCode`, `Quantity`, `BoughtPrice`)
SELECT
    CONCAT('C', t1.`InvoiceID`),
    t1.`StockCode`,
    t1.`Quantity` * -1,
    t1.`BoughtPrice` 
FROM ItemOrder t1
WHERE t1.`InvoiceID` = '536365';

-- COMMIT;
-- ROLLBACK;

START TRANSACTION;
INSERT INTO ItemOrder(`InvoiceID`, `StockCode`, `Quantity`, `BoughtPrice`)
SELECT
    CONCAT('C', t1.`InvoiceID`),
    t1.`StockCode`,
    -2, 
    t1.`BoughtPrice`
FROM ItemOrder t1
WHERE t1.`InvoiceID` = '536365'
  AND t1.`StockCode` = '85123A'
  AND t1.`Quantity` >= 2; 

SELECT * FROM ItemOrder
WHERE InvoiceID LIKE '%536365';

SELECT * FROM Invoices
WHERE InvoiceID LIKE '%536365';

-- COMMIT;
-- ROLLBACK;


-- Query 3: Regional Sales Breakdown
SELECT
    c.CountryOrigin,
    COUNT(DISTINCT i.InvoiceID) AS TotalCompletedInvoices,
    SUM(io.Quantity * io.BoughtPrice) AS TotalSalesRevenue
FROM Customers c
INNER JOIN Invoices i ON c.CustomerID = i.CustomerID
INNER JOIN ItemOrder io ON i.InvoiceID = io.InvoiceID
WHERE i.InvoiceID NOT LIKE 'C%'
GROUP BY c.CountryOrigin
ORDER BY TotalSalesRevenue DESC;


-- Query 4: VIP High-Spender Identification
SELECT
    t1.CustomerID,
    t1.CountryOrigin,
    SUM(t3.Quantity * t3.BoughtPrice) AS `Total Spent`
FROM Customers t1
INNER JOIN Invoices t2 ON t1.CustomerID = t2.CustomerID
INNER JOIN ItemOrder t3 ON t2.InvoiceID = t3.InvoiceID
WHERE t2.InvoiceID NOT LIKE 'C%'
GROUP BY t1.CustomerID, t1.CountryOrigin
HAVING `Total Spent` > (
    SELECT AVG(customer_spending)
    FROM (
        SELECT SUM(t2_sub.Quantity * t2_sub.BoughtPrice) AS customer_spending
        FROM Invoices t1_sub
        INNER JOIN ItemOrder t2_sub ON t1_sub.InvoiceID = t2_sub.InvoiceID
        WHERE t1_sub.InvoiceID NOT LIKE 'C%'
        GROUP BY t1_sub.CustomerID
    ) AS avg_table
)
ORDER BY `Total Spent` DESC;


-- Query 5: Product Performance & Cross-Selling
SELECT
    t1.StockCode,
    t5.ItemDescription,
    GROUP_CONCAT(DISTINCT t4.CountryOrigin ORDER BY t4.CountryOrigin SEPARATOR ', ') AS `Countries Sold To`
FROM ItemOrder t1
INNER JOIN Invoices t3 ON t1.InvoiceID = t3.InvoiceID
INNER JOIN Customers t4 ON t3.CustomerID = t4.CustomerID
INNER JOIN Items t5 ON t1.StockCode = t5.StockCode
WHERE t3.InvoiceID NOT LIKE 'C%'
GROUP BY t1.StockCode, t5.ItemDescription
HAVING
    COUNT(IF(t4.`CountryOrigin` = 'Germany', 1, NULL)) = 0
    AND COUNT(DISTINCT t4.CountryOrigin) >= 2;