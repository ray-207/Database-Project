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
-- Simulating a partial return of an invoice (You have to specify which item to return and how many to return)
SET @invoice = '536365';
SET @cancel = CONCAT('C', @invoice);
SET @item = '85123A';
SET @refund_qty = 2; 

-- basically, you want to do this, 
-- you first selec the amount of order you already cancelled,
-- then you just check weather you bought more item than you want and have returend, 
-- then just return

START TRANSACTION;

SELECT * FROM ItemOrder
WHERE InvoiceID = @cancel AND StockCode = @item;

SET @bought = (
    SELECT Quantity FROM ItemOrder
    WHERE InvoiceID = @invoice AND StockCode = @item
);

SET @returned = COALESCE((
    SELECT ABS(Quantity) FROM ItemOrder
    WHERE InvoiceID = @cancel AND StockCode = @item
), 0);

INSERT INTO Invoices(InvoiceID, InvoiceDate, CustomerID)
SELECT @cancel, NOW(), t1.CustomerID
FROM Invoices t1
WHERE t1.InvoiceID = @invoice
  AND @refund_qty > 0
  AND @bought - @returned >= @refund_qty
  AND NOT EXISTS (
      SELECT 1 FROM Invoices t2 WHERE t2.InvoiceID = @cancel
  );

INSERT INTO ItemOrder(InvoiceID, StockCode, Quantity, BoughtPrice)
SELECT @cancel, t1.StockCode, -@refund_qty, t1.BoughtPrice
FROM ItemOrder t1
WHERE t1.InvoiceID = @invoice
  AND t1.StockCode = @item
  AND @refund_qty > 0
  AND @bought - @returned >= @refund_qty
ON DUPLICATE KEY UPDATE
    Quantity = ItemOrder.Quantity - @refund_qty;

SELECT * FROM itemorder
WHERE InvoiceID LIKE '%536365';

SELECT * FROM invoices
WHERE InvoiceID like '%536365';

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