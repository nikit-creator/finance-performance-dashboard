-- Running in the Azure SQL database
CREATE TABLE dbo.Account (
    account_id INT PRIMARY KEY, account_name NVARCHAR(40), account_type NVARCHAR(10),
    base_budget DECIMAL(14,2));
INSERT INTO dbo.Account VALUES
(1,'Product Sales','Revenue',500000),(2,'Service Income','Revenue',200000),
(3,'Materials','COGS',260000),(4,'Salaries','Opex',150000),
(5,'Marketing','Opex',60000),(6,'Rent','Opex',40000);

CREATE TABLE dbo.Budget (
    month_start DATE, account_id INT REFERENCES dbo.Account(account_id),
    region NVARCHAR(10), amount DECIMAL(14,2),
    PRIMARY KEY (month_start, account_id, region));

CREATE TABLE dbo.Txn (
    txn_id INT IDENTITY PRIMARY KEY, txn_time DATETIME2(0),
    account_id INT REFERENCES dbo.Account(account_id),
    region NVARCHAR(10), amount DECIMAL(14,2));

CREATE TABLE dbo.LoadState (last_loaded DATETIME2(0));
GO
-- Budgets: 24 past months, this month and 11 ahead, growing 1% a month
DECLARE @start DATE = DATEADD(MONTH, -24, DATEFROMPARTS(YEAR(GETUTCDATE()), MONTH(GETUTCDATE()), 1));
WITH m AS (
    SELECT 0 AS n UNION ALL SELECT n + 1 FROM m WHERE n < 35
)
INSERT INTO dbo.Budget
SELECT DATEADD(MONTH, m.n, @start), a.account_id, r.region,
       a.base_budget * (1 + 0.01 * m.n)
FROM m CROSS JOIN dbo.Account a
CROSS JOIN (VALUES ('North'),('South'),('West')) AS r(region);

INSERT INTO dbo.LoadState VALUES (@start);
GO
-- Adds simulated transactions for all the time since the last run
CREATE OR ALTER PROCEDURE dbo.LoadTransactions
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    DECLARE @now DATETIME2(0) = SYSUTCDATETIME(), @from DATETIME2(0), @to DATETIME2(0),
            @month DATE, @next DATETIME2(0);
    SELECT @from = last_loaded FROM dbo.LoadState WITH (UPDLOCK);

    WHILE @from < @now
    BEGIN
        SET @month = DATEFROMPARTS(YEAR(@from), MONTH(@from), 1);
        SET @next = DATEADD(MONTH, 1, CAST(@month AS DATETIME2(0)));
        SET @to = CASE WHEN @next < @now THEN @next ELSE @now END;

        INSERT INTO dbo.Txn (txn_time, account_id, region, amount)
        SELECT @from, account_id, region,
               amount * DATEDIFF(SECOND, @from, @to) / DATEDIFF(SECOND, CAST(@month AS DATETIME2(0)), @next)
                      * (85 + ABS(CHECKSUM(NEWID())) % 31) / 100.0
        FROM dbo.Budget WHERE month_start = @month;

        SET @from = @to;
    END;

    UPDATE dbo.LoadState SET last_loaded = @from;
    COMMIT;
END;
GO
CREATE OR ALTER VIEW dbo.vFinance AS
WITH actual AS (
    SELECT DATEFROMPARTS(YEAR(txn_time), MONTH(txn_time), 1) AS month_start,
           account_id, region, SUM(amount) AS amount
    FROM dbo.Txn
    GROUP BY DATEFROMPARTS(YEAR(txn_time), MONTH(txn_time), 1), account_id, region
),
period AS (  -- share of each month completed, so this month is compared fairly
    SELECT b.*,
           CASE WHEN EOMONTH(b.month_start) < CAST(s.last_loaded AS DATE) THEN 1.0
                ELSE DATEDIFF(SECOND, CAST(b.month_start AS DATETIME2(0)), s.last_loaded) * 1.0
                     / (DAY(EOMONTH(b.month_start)) * 86400) END AS done
    FROM dbo.Budget b CROSS JOIN dbo.LoadState s
    WHERE b.month_start <= s.last_loaded
)
SELECT p.month_start, p.region, a.account_name, a.account_type,
       ISNULL(c.amount, 0) AS actual,
       p.amount * p.done AS budget,
       l.amount * p.done AS last_year
FROM period p
JOIN dbo.Account a ON a.account_id = p.account_id
LEFT JOIN actual c ON c.month_start = p.month_start
     AND c.account_id = p.account_id AND c.region = p.region
LEFT JOIN actual l ON l.month_start = DATEADD(YEAR, -1, p.month_start)
     AND l.account_id = p.account_id AND l.region = p.region;
GO
-- Loading the history
EXEC dbo.LoadTransactions;
