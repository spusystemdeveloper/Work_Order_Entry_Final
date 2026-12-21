/* Independent SELECT-only verification of the authorized 19251 -> 19244 mapping and reseed. */
USE [HO_PO_DB];
SET NOCOUNT ON;
IF DB_NAME()<>N'HO_PO_DB' OR @@SERVERNAME<>N'WIN-2847UGJBAV4'
    THROW 53920,'Wrong verification target.',1;
SELECT @@SERVERNAME AS ServerName,DB_NAME() AS DatabaseName,
       IDENT_CURRENT(N'dbo.Order') AS CurrentIdentity,
       (SELECT MAX(ID) FROM dbo.[Order]) AS MaxOrderID;
SELECT ID,StoreID,CustomerID,Closed,[Type],[Time],LastUpdated,Total,Tax
FROM dbo.[Order] WHERE ID IN(19244,19251);
SELECT ID,OrderID,ItemID,QuantityOnOrder,Price,FullPrice FROM dbo.OrderEntry
WHERE OrderID IN(19244,19251) ORDER BY ID;
SELECT id,OrderID,GroupTo,Status FROM dbo.Queueing
WHERE OrderID IN(19244,19251) OR GroupTo IN(19244,19251);
SELECT id,OrderId,ItemID,FullPrice,Price,UpdatedPrice FROM dbo.SOD_WO_LOGS
WHERE OrderId IN(19244,19251);
SELECT OrderID,EventName,COUNT_BIG(*) AS EventRows FROM dbo.SOD_WO_History
WHERE OrderID IN(19244,19251) GROUP BY OrderID,EventName ORDER BY OrderID,EventName;
SELECT ItemID,[Type],ReferenceID,COUNT_BIG(*) AS LogRows
FROM dbo.SOD_Item_Logs
WHERE ItemID IN(51242,51243)
AND ReferenceID IN('19244','19251') AND [Type] IN('Order Entry Logs','Order Update Logs')
GROUP BY ItemID,[Type],ReferenceID ORDER BY ItemID,[Type];
SELECT ID,ItemLookupCode,Quantity,QuantityCommitted FROM dbo.Item
WHERE ID IN(51242,51243) ORDER BY ID;
SELECT OBJECT_NAME(t.parent_id) AS TableName,t.name AS TriggerName,t.is_disabled,
CONVERT(varchar(64),HASHBYTES('SHA2_256',m.definition),2) AS DefinitionHash
FROM sys.triggers t JOIN sys.sql_modules m ON m.object_id=t.object_id
WHERE OBJECT_NAME(t.parent_id) IN(N'Order',N'OrderEntry',N'Queueing',N'SOD_WO_LOGS',N'SOD_WO_History',N'SOD_Item_Logs',N'Transaction',N'Journal',N'OrderHistory')
ORDER BY TableName,TriggerName;
IF (SELECT COUNT(*) FROM dbo.[Order] WHERE ID=19244 AND Closed=0 AND [Type]=2 AND Total=13000.0000 AND Tax=0 AND CustomerID=71)<>1
 OR EXISTS(SELECT 1 FROM dbo.[Order] WHERE ID=19251)
 OR EXISTS(SELECT 1 FROM dbo.OrderEntry WHERE OrderID=19251)
 OR EXISTS(SELECT 1 FROM dbo.Queueing WHERE OrderID=19251 OR GroupTo=19251)
 OR EXISTS(SELECT 1 FROM dbo.SOD_WO_LOGS WHERE OrderId=19251)
 OR EXISTS(SELECT 1 FROM dbo.SOD_WO_History WHERE OrderID=19251)
 OR (SELECT COUNT(*) FROM dbo.OrderEntry WHERE OrderID=19244 AND ID IN(62746,62747))<>2
 OR (SELECT COUNT(*) FROM dbo.Queueing WHERE OrderID=19244 AND GroupTo=19244 AND id=46269)<>1
 OR (SELECT COUNT(*) FROM dbo.SOD_WO_LOGS WHERE OrderId=19244 AND id IN(846,847))<>2
 OR (SELECT COUNT(*) FROM dbo.SOD_WO_History WHERE OrderID=19244)<>9
 OR (SELECT COUNT(*) FROM dbo.SOD_WO_History WHERE OrderID=19244 AND EventName=N'Order ID changed')<>1
 OR (SELECT COUNT(*) FROM dbo.SOD_Item_Logs WHERE ItemID IN(51242,51243) AND ReferenceID='19244' AND [Type] IN('Order Entry Logs','Order Update Logs'))<>3
 OR EXISTS(SELECT 1 FROM dbo.SOD_Item_Logs WHERE ItemID IN(51242,51243) AND ReferenceID='19251' AND [Type] IN('Order Entry Logs','Order Update Logs'))
 OR (SELECT COUNT(*) FROM dbo.InventoryTransferLog WHERE (ID=52003 AND ReferenceID=19244) OR (ID IN(52035,52036) AND ReferenceID=19251))<>3
 OR IDENT_CURRENT(N'dbo.Order')<>19244
 OR (SELECT MAX(ID) FROM dbo.[Order])<>19244
    THROW 53921,'Post-repair reference/count/identity verification failed. Keep clients closed.',1;
IF EXISTS(SELECT 1 FROM (VALUES(51242,1000.0,1000.0),(51243,1000.0,1000.0)) e(ID,Quantity,QuantityCommitted)
 LEFT JOIN dbo.Item i ON i.ID=e.ID WHERE i.ID IS NULL OR i.Quantity<>e.Quantity OR i.QuantityCommitted<>e.QuantityCommitted)
    THROW 53922,'Inventory differs from the pre-repair audit. Keep clients closed.',1;
SELECT N'VERIFIED: requested 19251 -> 19244 mapping, lines 62746/62747, queue 46269, approvals 846/847, nine audit events, unchanged inventory, and Order identity reseeded to 19244.' AS Verification;
