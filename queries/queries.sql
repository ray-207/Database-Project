USE kodesdb;

-- Query 1: Price Adjustment Campaign
START TRANSACTION;

INSERT INTO ItemHistory(StockCode, PreviousPrice)
SELECT StockCode, CurrentPrice
FROM Items
WHERE CurrentPrice < 5.00

UPDATE Items
SET CurrentPricePrice = CurrentPrice * 1.08
WHERE Price < 5.00;

SELECT * FROM items WHERE StockCode IN(SELECT StockCode IN ItemHistory);

-- COMMIT;
-- ROLLBACK;


-- Query 2: Order Cancellation Processing
START TRANSACTION;

INSERT INTO Invoices(`InvoiceID`, `InvoiceDate`, `CustomerID`)
SELECT CONCAT('C', `InvoiceID`), NOW(), `CustomerID`
FROM Invoices
WHERE `InvoiceID` = '536365'
  AND NOT EXISTS (SELECT 1 FROM Invoices WHERE `InvoiceID` = 'C536365');

-- Item already returned before -> merge into the existing return row
UPDATE ItemOrder
SET `Quantity` = `Quantity` - 1 -- Change 1 to n
WHERE `InvoiceID` = 'C536365' AND `StockCode` = '85123A';

--First return of this item -> new return row (skipped if Step 2 already found it)
INSERT INTO ItemOrder(`InvoiceID`, `StockCode`, `Quantity`, `BoughtPrice`)
SELECT 'C536365', `StockCode`, -1, `BoughtPrice` -- Change 1 to n (keep the minus sign)
FROM ItemOrder
WHERE `InvoiceID` = '536365' AND `StockCode` = '85123A'
  AND NOT EXISTS (SELECT 1 FROM ItemOrder WHERE `InvoiceID` = 'C536365' AND `StockCode` = '85123A');


-- Result of Query 2
SELECT
    t1.InvoiceID AS `Original Invoice`,
    t2.InvoiceID AS `Return Invoice`,
    t1.StockCode,
    t3.ItemDescription,
    t1.Quantity AS `Bought`,
    IFNULL(ABS(t2.Quantity), 0) AS `Returned`,
    t1.Quantity - IFNULL(ABS(t2.Quantity), 0) AS `Kept by Customer`,
    t1.BoughtPrice,
    IFNULL(ABS(t2.Quantity), 0) * t1.BoughtPrice AS `Refund`,
    t3.StockAvailable AS `Current Stock`
FROM ItemOrder t1
LEFT JOIN ItemOrder t2 ON t2.InvoiceID = CONCAT('C', t1.InvoiceID)
                      AND t2.StockCode = t1.StockCode
INNER JOIN Items t3 ON t3.StockCode = t1.StockCode
WHERE t1.InvoiceID = '536365'
ORDER BY t1.StockCode;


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