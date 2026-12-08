USE kodesdb;
    
-- The line below is to enable local import. 
-- However, there may be additional settings you need to do at MySQL Workbench 8.0.* 
SET GLOBAL local_infile = ON;

DROP TRIGGER IF EXISTS stock_inventory_update;

LOAD DATA LOCAL INFILE 'C:/your/path/to/customers.csv/here'
INTO TABLE Customers
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(CustomerID, CountryOrigin);


LOAD DATA LOCAL INFILE 'C:/your/path/to/invoice.csv/here'
INTO TABLE Invoices
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(InvoiceID, InvoiceDate, CustomerID);



LOAD DATA LOCAL INFILE 'C:/your/path/to/items.csv/here'
INTO TABLE Items
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(StockCode, ItemDescription, CurrentPrice, StockAvailable);

LOAD DATA LOCAL INFILE 'C:/your/path/to/itemOrder.csv/here'
INTO TABLE ItemOrder
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(InvoiceID, StockCode, Quantity, BoughtPrice); 

SELECT 'Customers' AS TableName, COUNT(*) AS TotalRows FROM Customers
UNION ALL SELECT 'Invoices', COUNT(*) FROM Invoices
UNION ALL SELECT 'Items', COUNT(*) FROM Items
UNION ALL SELECT 'ItemOrder', COUNT(*) FROM ItemOrder
UNION ALL SELECT 'ItemHistory', COUNT(*) FROM ItemHistory; 