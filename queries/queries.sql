use kodesdb;

-- Query 1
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

-- Query 2
START TRANSACTION;
SET SQL_SAFE_UPDATES = 0;
SET SQL_SAFE_UPDATES = 1; -- After ur done
INSERT INTO Invoices(`InvoiceID`, `InvoiceDate`, `CustomerID`) 
VALUES
(CONCAT('C', '536365'), NOW(), '17850'); -- Example InvoiceID is 536365, the customerID is gotten from the same row in the invoices table

-- COMMIT;
-- ROLLBACK;

START TRANSACTION;
--- Simulating a full return of an invoice
INSERT INTO itemorder(`Quantity`, `InvoiceID`, `StockCode`)
SELECT
    t1.`Quantity` * -1,
    CONCAT('C', t2.`InvoiceID`),
    t1.`StockCode`
FROM itemorder t1
INNER JOIN invoices t2 ON t1.`InvoiceID` = t2.`InvoiceID`
WHERE t2.InvoiceID = '536365';
-- COMMIT;
-- ROLLBACK;

START TRANSACTION;
-- Simulating a partial return of an invoice (You have to specify which item to return and how many to return)
INSERT INTO itemorder(`Quantity`, `InvoiceID`, `StockCode`)
SELECT
    t1.`Quantity` * -1 + (t1.`Quantity` - 2), -- Specify the quantity you want to return. In this case, 2
    CONCAT('C', t2.`InvoiceID`),
    t1.`StockCode`
FROM itemorder t1
INNER JOIN invoices t2 ON t1.`InvoiceID` = t2.`InvoiceID`
WHERE t2.InvoiceID = '536365' and t1.`StockCode` = '85123A';

SELECT * FROM itemorder
WHERE InvoiceID LIKE '%536365';

SELECT * FROM invoices
WHERE InvoiceID like '%536365';

-- COMMIT;
-- ROLLBACK;

-- Query 3:
SELECT 
    c.CountryOrigin,
    COUNT(DISTINCT i.InvoiceID) AS TotalCompletedInvoices,
    SUM(io.Quantity * t.Price) AS TotalSalesRevenue
FROM Customers c
INNER JOIN Invoices i ON c.CustomerID = i.CustomerID
INNER JOIN ItemOrder io ON i.InvoiceID = io.InvoiceID
INNER JOIN Items t ON io.StockCode = t.StockCode
WHERE i.InvoiceID NOT LIKE 'C%'
GROUP BY c.CountryOrigin
ORDER BY TotalSalesRevenue DESC;

-- Query 4:
SELECT 
    t1.CustomerID, 
    t1.CountryOrigin,
    SUM(t3.Quantity * t4.Price) AS `Total Spent`
FROM Customers t1
INNER JOIN Invoices t2 ON t1.CustomerID = t2.CustomerID
INNER JOIN ItemOrder t3 ON t2.InvoiceID = t3.InvoiceID
INNER JOIN Items t4 ON t4.StockCode = t3.StockCode
WHERE t2.InvoiceID NOT LIKE 'C%'
GROUP BY t1.CustomerID, t1.CountryOrigin
HAVING `Total Spent` > ( 
    SELECT AVG(customer_spending) 
    FROM (
        SELECT SUM(t2_sub.Quantity * t3_sub.Price) AS customer_spending
        FROM Invoices t1_sub
        INNER JOIN ItemOrder t2_sub ON t1_sub.InvoiceID = t2_sub.InvoiceID
        INNER JOIN Items t3_sub ON t2_sub.StockCode = t3_sub.StockCode
        WHERE t1_sub.InvoiceID NOT LIKE 'C%'
        GROUP BY t1_sub.CustomerID
    ) AS avg_table
)
ORDER BY `Total Spent` DESC;

-- Query 5:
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