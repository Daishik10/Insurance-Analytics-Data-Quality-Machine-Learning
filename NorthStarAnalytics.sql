
USE NorthStarPCAnalytics;
GO


-- 01. CREATE REQUIRED SCHEMAS
-- This makes sure the database has the schemas used by the project.
-- stg = source/staging data
-- dq  = data-quality exceptions
-- rpt = reporting/Power BI layer
--

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'stg'
)
BEGIN
    EXEC('CREATE SCHEMA stg');
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'dq'
)
BEGIN
    EXEC('CREATE SCHEMA dq');
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'rpt'
)
BEGIN
    EXEC('CREATE SCHEMA rpt');
END;
GO


-- 02. MOVE IMPORTED DBO TABLES TO STG IF NECESSARY



IF OBJECT_ID('dbo.Dates', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Dates', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Dates;
GO

IF OBJECT_ID('dbo.Products', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Products', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Products;
GO

IF OBJECT_ID('dbo.Agents', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Agents', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Agents;
GO

IF OBJECT_ID('dbo.Underwriters', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Underwriters', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Underwriters;
GO

IF OBJECT_ID('dbo.Adjusters', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Adjusters', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Adjusters;
GO

IF OBJECT_ID('dbo.Customers', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Customers', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Customers;
GO

IF OBJECT_ID('dbo.UnderwritingApplications', 'U') IS NOT NULL
   AND OBJECT_ID('stg.UnderwritingApplications', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.UnderwritingApplications;
GO

IF OBJECT_ID('dbo.Policies', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Policies', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Policies;
GO

IF OBJECT_ID('dbo.PremiumTransactions', 'U') IS NOT NULL
   AND OBJECT_ID('stg.PremiumTransactions', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.PremiumTransactions;
GO

IF OBJECT_ID('dbo.Claims', 'U') IS NOT NULL
   AND OBJECT_ID('stg.Claims', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.Claims;
GO

IF OBJECT_ID('dbo.ClaimPayments', 'U') IS NOT NULL
   AND OBJECT_ID('stg.ClaimPayments', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.ClaimPayments;
GO

IF OBJECT_ID('dbo.ClaimReserves', 'U') IS NOT NULL
   AND OBJECT_ID('stg.ClaimReserves', 'U') IS NULL
    ALTER SCHEMA stg TRANSFER dbo.ClaimReserves;
GO


-- 03. VERIFY THAT ALL 12 TABLES EXIST
-- This is the first checkpoint after CSV import.
--

SELECT
    TableName,
    CASE
        WHEN OBJECT_ID('stg.' + TableName, 'U') IS NOT NULL
            THEN 'FOUND'
        ELSE 'MISSING'
    END AS TableStatus
FROM
(
    VALUES
        ('Dates'),
        ('Products'),
        ('Agents'),
        ('Underwriters'),
        ('Adjusters'),
        ('Customers'),
        ('UnderwritingApplications'),
        ('Policies'),
        ('PremiumTransactions'),
        ('Claims'),
        ('ClaimPayments'),
        ('ClaimReserves')
) AS T(TableName)
ORDER BY TableName;
GO


-- 04. ROW-COUNT RECONCILIATION
-- This verifies that all expected rows were imported.

-- TOTAL ROWS ACROSS ALL 12 TABLES --

SELECT SUM(TotalRows) AS TotalRowsAllTables
FROM (
    SELECT COUNT_BIG(*) AS TotalRows FROM stg.Dates
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Products
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Agents
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Underwriters
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Adjusters
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Customers
    UNION ALL SELECT COUNT_BIG(*) FROM stg.UnderwritingApplications
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Policies
    UNION ALL SELECT COUNT_BIG(*) FROM stg.PremiumTransactions
    UNION ALL SELECT COUNT_BIG(*) FROM stg.Claims
    UNION ALL SELECT COUNT_BIG(*) FROM stg.ClaimPayments
    UNION ALL SELECT COUNT_BIG(*) FROM stg.ClaimReserves
) AS RowCounts;

-- 05. TOTAL ROW-COUNT CHECK
-- This is a high-level import reconciliation.
--

-- TOTAL ROW COUNT FOR ALL TABLES --

SELECT 'Dates' AS TableName, COUNT_BIG(*) AS TotalRows
FROM stg.Dates

UNION ALL

SELECT 'Products', COUNT_BIG(*)
FROM stg.Products

UNION ALL

SELECT 'Agents', COUNT_BIG(*)
FROM stg.Agents

UNION ALL

SELECT 'Underwriters', COUNT_BIG(*)
FROM stg.Underwriters

UNION ALL

SELECT 'Adjusters', COUNT_BIG(*)
FROM stg.Adjusters

UNION ALL

SELECT 'Customers', COUNT_BIG(*)
FROM stg.Customers

UNION ALL

SELECT 'UnderwritingApplications', COUNT_BIG(*)
FROM stg.UnderwritingApplications

UNION ALL

SELECT 'Policies', COUNT_BIG(*)
FROM stg.Policies

UNION ALL

SELECT 'PremiumTransactions', COUNT_BIG(*)
FROM stg.PremiumTransactions

UNION ALL

SELECT 'Claims', COUNT_BIG(*)
FROM stg.Claims

UNION ALL

SELECT 'ClaimPayments', COUNT_BIG(*)
FROM stg.ClaimPayments

UNION ALL

SELECT 'ClaimReserves', COUNT_BIG(*)
FROM stg.ClaimReserves

ORDER BY TableName;


-- 06. CHECK PRIMARY KEYS
-- Every table should have its expected primary key.
--

SELECT
    s.name AS SchemaName,
    t.name AS TableName,
    kc.name AS PrimaryKeyName,
    c.name AS PrimaryKeyColumn
FROM sys.tables t
JOIN sys.schemas s
    ON t.schema_id = s.schema_id
JOIN sys.key_constraints kc
    ON t.object_id = kc.parent_object_id
JOIN sys.index_columns ic
    ON kc.parent_object_id = ic.object_id
    AND kc.unique_index_id = ic.index_id
JOIN sys.columns c
    ON ic.object_id = c.object_id
    AND ic.column_id = c.column_id
WHERE s.name = 'stg'
  AND kc.type = 'PK'
ORDER BY t.name;
GO


-- 07. CHECK FOREIGN KEYS
-- This shows the relationships SQL Server knows about.
--

SELECT
    fk.name AS ForeignKeyName,
    OBJECT_NAME(fkc.parent_object_id) AS ChildTable,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS ChildColumn,
    OBJECT_NAME(fkc.referenced_object_id) AS ParentTable,
    COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS ParentColumn
FROM sys.foreign_key_columns fkc
JOIN sys.foreign_keys fk
    ON fkc.constraint_object_id = fk.object_id
WHERE OBJECT_SCHEMA_NAME(fkc.parent_object_id) = 'stg'
ORDER BY ChildTable, ChildColumn;


-- 08. NULL AND BLANK VALUE PROFILING
-- This checks every column in every stg table.
--
-- NULL is missing.
-- Blank text is also treated as missing.
--
-- IMPORTANT:
-- A NULL is not automatically an error.
-- For example, DeclineReason can legitimately be NULL
-- for an approved application.
--

DECLARE @SQL NVARCHAR(MAX) = '';

SELECT @SQL = @SQL + '
SELECT
    ''' + s.name + '.' + t.name + ''' AS TableName,
    ''' + c.name + ''' AS ColumnName,
    COUNT(*) AS NullCount
FROM ' + QUOTENAME(s.name) + '.' + QUOTENAME(t.name) + '
WHERE ' + QUOTENAME(c.name) + ' IS NULL
HAVING COUNT(*) > 0;
'
FROM sys.tables t
JOIN sys.schemas s
    ON t.schema_id = s.schema_id
JOIN sys.columns c
    ON t.object_id = c.object_id
WHERE s.name = 'stg';

EXEC sp_executesql @SQL;


-- 09. SPECIFIC CUSTOMER NULL CHECK
-- Email is optional-quality information.
-- Phone is expected to be populated.
--

SELECT
    COUNT(*) AS TotalCustomers,
    SUM
    (
        CASE
            WHEN Email IS NULL
              OR LTRIM(RTRIM(Email)) = ''
            THEN 1
            ELSE 0
        END
    ) AS MissingEmail,
    SUM
    (
        CASE
            WHEN Phone IS NULL
              OR LTRIM(RTRIM(Phone)) = ''
            THEN 1
            ELSE 0
        END
    ) AS MissingPhone
FROM stg.Customers;



-- 10. DUPLICATE CLAIM NUMBER CHECK
-- ClaimID is the technical primary key.
-- ClaimNumber is the business key and is expected to be unique.
--

SELECT
    ClaimNumber,
    COUNT(*) AS DuplicateCount
FROM stg.Claims
GROUP BY ClaimNumber
HAVING COUNT(*) > 1
ORDER BY DuplicateCount DESC;



-- 11. DUPLICATE PREMIUM MONTH CHECK
-- PremiumTransactions has a monthly grain:
-- one policy term per accounting month.
--

SELECT
    PolicyID,
    AccountingMonthEnd,
    COUNT(*) AS DuplicateCount
FROM stg.PremiumTransactions
GROUP BY
    PolicyID,
    AccountingMonthEnd
HAVING COUNT(*) > 1
ORDER BY DuplicateCount DESC;



-- 12. REFERENTIAL INTEGRITY CHECKS
-- These are explicit orphan checks.
-- Expected result: 0 for every relationship.
--

SELECT
    'Applications -> Customers' AS Relationship,
    COUNT(*) AS OrphanCount
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Customers c
    ON a.CustomerID = c.CustomerID
WHERE c.CustomerID IS NULL

UNION ALL

SELECT
    'Applications -> Agents',
    COUNT(*)
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Agents ag
    ON a.AgentID = ag.AgentID
WHERE ag.AgentID IS NULL

UNION ALL

SELECT
    'Applications -> Products',
    COUNT(*)
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Products p
    ON a.ProductID = p.ProductID
WHERE p.ProductID IS NULL

UNION ALL

SELECT
    'Applications -> Underwriters',
    COUNT(*)
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Underwriters u
    ON a.UnderwriterID = u.UnderwriterID
WHERE u.UnderwriterID IS NULL

UNION ALL

SELECT
    'Policies -> Applications',
    COUNT(*)
FROM stg.Policies p
LEFT JOIN stg.UnderwritingApplications a
    ON p.SourceApplicationID = a.ApplicationID
WHERE a.ApplicationID IS NULL

UNION ALL

SELECT
    'Policies -> Customers',
    COUNT(*)
FROM stg.Policies p
LEFT JOIN stg.Customers c
    ON p.CustomerID = c.CustomerID
WHERE c.CustomerID IS NULL

UNION ALL

SELECT
    'Policies -> Agents',
    COUNT(*)
FROM stg.Policies p
LEFT JOIN stg.Agents a
    ON p.AgentID = a.AgentID
WHERE a.AgentID IS NULL

UNION ALL

SELECT
    'Policies -> Products',
    COUNT(*)
FROM stg.Policies p
LEFT JOIN stg.Products pr
    ON p.ProductID = pr.ProductID
WHERE pr.ProductID IS NULL

UNION ALL

SELECT
    'Policies -> Underwriters',
    COUNT(*)
FROM stg.Policies p
LEFT JOIN stg.Underwriters u
    ON p.UnderwriterID = u.UnderwriterID
WHERE u.UnderwriterID IS NULL

UNION ALL

SELECT
    'PremiumTransactions -> Policies',
    COUNT(*)
FROM stg.PremiumTransactions pt
LEFT JOIN stg.Policies p
    ON pt.PolicyID = p.PolicyID
WHERE p.PolicyID IS NULL

UNION ALL

SELECT
    'Claims -> Policies',
    COUNT(*)
FROM stg.Claims c
LEFT JOIN stg.Policies p
    ON c.PolicyID = p.PolicyID
WHERE p.PolicyID IS NULL

UNION ALL

SELECT
    'Claims -> Customers',
    COUNT(*)
FROM stg.Claims c
LEFT JOIN stg.Customers cu
    ON c.CustomerID = cu.CustomerID
WHERE cu.CustomerID IS NULL

UNION ALL

SELECT
    'Claims -> Products',
    COUNT(*)
FROM stg.Claims c
LEFT JOIN stg.Products p
    ON c.ProductID = p.ProductID
WHERE p.ProductID IS NULL

UNION ALL

SELECT
    'Claims -> Adjusters',
    COUNT(*)
FROM stg.Claims c
LEFT JOIN stg.Adjusters a
    ON c.AdjusterID = a.AdjusterID
WHERE a.AdjusterID IS NULL

UNION ALL

SELECT
    'ClaimPayments -> Claims',
    COUNT(*)
FROM stg.ClaimPayments cp
LEFT JOIN stg.Claims c
    ON cp.ClaimID = c.ClaimID
WHERE c.ClaimID IS NULL

UNION ALL

SELECT
    'ClaimReserves -> Claims',
    COUNT(*)
FROM stg.ClaimReserves cr
LEFT JOIN stg.Claims c
    ON cr.ClaimID = c.ClaimID
WHERE c.ClaimID IS NULL;



-- 13. CREATE DATA QUALITY EXCEPTION LOG
-- This table stores every failed business rule.
--

IF OBJECT_ID('dq.DataQualityExceptions', 'U') IS NULL
BEGIN
    CREATE TABLE dq.DataQualityExceptions
    (
        ExceptionID bigint IDENTITY(1,1) PRIMARY KEY,
        RuleID varchar(10) NOT NULL,
        TableName varchar(100) NOT NULL,
        RecordID varchar(50) NOT NULL,
        ColumnName varchar(100) NULL,
        Severity varchar(20) NOT NULL,
        IssueDescription varchar(500) NOT NULL,
        DetectedAt datetime2 NOT NULL
            DEFAULT SYSDATETIME()
    );
END
ELSE
BEGIN
    TRUNCATE TABLE dq.DataQualityExceptions;
END;
GO



------------------------------------------------------------------CHECKING BUSINESS RULES-----------------------------------------------------------------------------------

-- 14. BR001 - REFERENTIAL INTEGRITY
-- Every foreign key should point to a valid parent record.
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'UnderwritingApplications',
    a.ApplicationID,
    'CustomerID',
    'Critical',
    'Application references a CustomerID that does not exist.'
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Customers c
    ON a.CustomerID = c.CustomerID
WHERE c.CustomerID IS NULL;


INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'UnderwritingApplications',
    a.ApplicationID,
    'AgentID',
    'Critical',
    'Application references an AgentID that does not exist.'
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Agents ag
    ON a.AgentID = ag.AgentID
WHERE ag.AgentID IS NULL;


INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'UnderwritingApplications',
    a.ApplicationID,
    'ProductID',
    'Critical',
    'Application references a ProductID that does not exist.'
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Products p
    ON a.ProductID = p.ProductID
WHERE p.ProductID IS NULL;


INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'UnderwritingApplications',
    a.ApplicationID,
    'UnderwriterID',
    'Critical',
    'Application references an UnderwriterID that does not exist.'
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Underwriters u
    ON a.UnderwriterID = u.UnderwriterID
WHERE u.UnderwriterID IS NULL;


INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Policies',
    p.PolicyID,
    'SourceApplicationID',
    'Critical',
    'Policy references an application that does not exist.'
FROM stg.Policies p
LEFT JOIN stg.UnderwritingApplications a
    ON p.SourceApplicationID = a.ApplicationID
WHERE a.ApplicationID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Policies',
    p.PolicyID,
    'CustomerID',
    'Critical',
    'Policy references a CustomerID that does not exist.'
FROM stg.Policies p
LEFT JOIN stg.Customers c
    ON p.CustomerID = c.CustomerID
WHERE c.CustomerID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Policies',
    p.PolicyID,
    'AgentID',
    'Critical',
    'Policy references an AgentID that does not exist.'
FROM stg.Policies p
LEFT JOIN stg.Agents a
    ON p.AgentID = a.AgentID
WHERE a.AgentID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Policies',
    p.PolicyID,
    'ProductID',
    'Critical',
    'Policy references a ProductID that does not exist.'
FROM stg.Policies p
LEFT JOIN stg.Products pr
    ON p.ProductID = pr.ProductID
WHERE pr.ProductID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Policies',
    p.PolicyID,
    'UnderwriterID',
    'Critical',
    'Policy references an UnderwriterID that does not exist.'
FROM stg.Policies p
LEFT JOIN stg.Underwriters u
    ON p.UnderwriterID = u.UnderwriterID
WHERE u.UnderwriterID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'PremiumTransactions',
    pt.PremiumRecordID,
    'PolicyID',
    'Critical',
    'Premium transaction references a PolicyID that does not exist.'
FROM stg.PremiumTransactions pt
LEFT JOIN stg.Policies p
    ON pt.PolicyID = p.PolicyID
WHERE p.PolicyID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Claims',
    c.ClaimID,
    'PolicyID',
    'Critical',
    'Claim references a PolicyID that does not exist.'
FROM stg.Claims c
LEFT JOIN stg.Policies p
    ON c.PolicyID = p.PolicyID
WHERE p.PolicyID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Claims',
    c.ClaimID,
    'CustomerID',
    'Critical',
    'Claim references a CustomerID that does not exist.'
FROM stg.Claims c
LEFT JOIN stg.Customers cu
    ON c.CustomerID = cu.CustomerID
WHERE cu.CustomerID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Claims',
    c.ClaimID,
    'ProductID',
    'Critical',
    'Claim references a ProductID that does not exist.'
FROM stg.Claims c
LEFT JOIN stg.Products p
    ON c.ProductID = p.ProductID
WHERE p.ProductID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'Claims',
    c.ClaimID,
    'AdjusterID',
    'Critical',
    'Claim references an AdjusterID that does not exist.'
FROM stg.Claims c
LEFT JOIN stg.Adjusters a
    ON c.AdjusterID = a.AdjusterID
WHERE a.AdjusterID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'ClaimPayments',
    cp.PaymentID,
    'ClaimID',
    'Critical',
    'Payment references a ClaimID that does not exist.'
FROM stg.ClaimPayments cp
LEFT JOIN stg.Claims c
    ON cp.ClaimID = c.ClaimID
WHERE c.ClaimID IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR001',
    'ClaimReserves',
    cr.ReserveTransactionID,
    'ClaimID',
    'Critical',
    'Reserve transaction references a ClaimID that does not exist.'
FROM stg.ClaimReserves cr
LEFT JOIN stg.Claims c
    ON cr.ClaimID = c.ClaimID
WHERE c.ClaimID IS NULL;
GO


-- 15. BR002 - RISK SCORE MUST BE 1 TO 100
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR002',
    'UnderwritingApplications',
    ApplicationID,
    'RiskScore',
    'High',
    'RiskScore is outside the valid 1-100 range.'
FROM stg.UnderwritingApplications
WHERE RiskScore NOT BETWEEN 1 AND 100;



-- 16. BR003 - DECISION DATE CANNOT PRECEDE APPLICATION DATE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR003',
    'UnderwritingApplications',
    ApplicationID,
    'DecisionDate',
    'High',
    'DecisionDate occurs before ApplicationDate.'
FROM stg.UnderwritingApplications
WHERE DecisionDate < ApplicationDate;



-- 17. BR004 - DECLINED APPLICATION REQUIRES DECLINE REASON
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR004',
    'UnderwritingApplications',
    ApplicationID,
    'DeclineReason',
    'Medium',
    'Declined application does not contain a decline reason.'
FROM stg.UnderwritingApplications
WHERE FinalDecision = 'Declined'
  AND NULLIF(LTRIM(RTRIM(DeclineReason)), '') IS NULL;
GO


-- 18. BR005 - APPROVED LIMIT MUST RESPECT UNDERWRITER AUTHORITY
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR005',
    'UnderwritingApplications',
    a.ApplicationID,
    'RequestedLimit',
    'High',
    'Approved requested limit exceeds the underwriter authority limit.'
FROM stg.UnderwritingApplications a
JOIN stg.Underwriters u
    ON a.UnderwriterID = u.UnderwriterID
WHERE a.FinalDecision = 'Approved'
  AND a.RequestedLimit > u.AuthorityLimit;
GO


-- 19. BR006 - POLICY EXPIRATION MUST BE AFTER EFFECTIVE DATE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR006',
    'Policies',
    PolicyID,
    'ExpirationDate',
    'Critical',
    'ExpirationDate is not after EffectiveDate.'
FROM stg.Policies
WHERE ExpirationDate <= EffectiveDate;
GO


-- 20. BR007 - CANCELLED POLICY REQUIRES CANCELLATION INFORMATION
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR007',
    'Policies',
    PolicyID,
    'CancellationDate/CancellationReason',
    'Medium',
    'Cancelled policy is missing CancellationDate or CancellationReason.'
FROM stg.Policies
WHERE PolicyStatus = 'Cancelled'
  AND
  (
        CancellationDate IS NULL
        OR NULLIF(LTRIM(RTRIM(CancellationReason)), '') IS NULL
  );



-- 21. BR008 - LOSS DATE MUST BE INSIDE POLICY COVERAGE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR008',
    'Claims',
    c.ClaimID,
    'LossDate',
    'Critical',
    'LossDate falls outside the policy coverage period.'
FROM stg.Claims c
JOIN stg.Policies p
    ON c.PolicyID = p.PolicyID
WHERE c.LossDate < p.EffectiveDate
   OR c.LossDate > p.ExpirationDate
   OR
   (
       p.CancellationDate IS NOT NULL
       AND c.LossDate > p.CancellationDate
   );
GO


-- 22. BR009 - REPORTED DATE CANNOT PRECEDE LOSS DATE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR009',
    'Claims',
    ClaimID,
    'ReportedDate',
    'High',
    'ReportedDate occurs before LossDate.'
FROM stg.Claims
WHERE ReportedDate < LossDate;
GO


-- 23. BR010 - CLOSED CLAIM MUST HAVE CLOSE DATE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR010',
    'Claims',
    ClaimID,
    'ClaimCloseDate',
    'High',
    'Claim is Closed but ClaimCloseDate is NULL.'
FROM stg.Claims
WHERE ClaimStatus = 'Closed'
  AND ClaimCloseDate IS NULL;
GO


-- 24. BR011 - CLAIM NUMBER MUST BE UNIQUE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR011',
    'Claims',
    ClaimID,
    'ClaimNumber',
    'Critical',
    'ClaimNumber appears more than once.'
FROM stg.Claims
WHERE ClaimNumber IN
(
    SELECT ClaimNumber
    FROM stg.Claims
    GROUP BY ClaimNumber
    HAVING COUNT(*) > 1
);
GO


-- 25. BR012 - PAYMENT DATE CANNOT PRECEDE CLAIM REPORTED DATE
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR012',
    'ClaimPayments',
    cp.PaymentID,
    'PaymentDate',
    'High',
    'PaymentDate occurs before the claim ReportedDate.'
FROM stg.ClaimPayments cp
JOIN stg.Claims c
    ON cp.ClaimID = c.ClaimID
WHERE cp.PaymentDate < c.ReportedDate;
GO


-- 26. BR013 - ISSUED PAYMENT MUST BE GREATER THAN ZERO
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR013',
    'ClaimPayments',
    PaymentID,
    'PaymentAmount',
    'High',
    'Issued payment has a zero or negative PaymentAmount.'
FROM stg.ClaimPayments
WHERE PaymentStatus = 'Issued'
  AND PaymentAmount <= 0;
GO


-- 27. BR014 - RESERVE ARITHMETIC MUST ROLL FORWARD
--

;WITH ReserveHistory AS
(
    SELECT
        ClaimID,
        ReserveType,
        ReserveTransactionID,
        TransactionDate,
        ReserveChangeAmount,
        EndingReserveAmount,

        LAG(EndingReserveAmount)
            OVER
            (
                PARTITION BY ClaimID, ReserveType
                ORDER BY TransactionDate, ReserveTransactionID
            ) AS PriorEndingReserve

    FROM stg.ClaimReserves
)
INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR014',
    'ClaimReserves',
    ReserveTransactionID,
    'EndingReserveAmount',
    'High',
    'Ending reserve does not equal prior ending reserve plus reserve change.'
FROM ReserveHistory
WHERE PriorEndingReserve IS NOT NULL
  AND ABS
  (
      PriorEndingReserve
      + ReserveChangeAmount
      - EndingReserveAmount
  ) > 0.01;
GO


-- 28. BR015 - PREMIUM TRANSACTIONS MUST RECONCILE TO POLICY
--

;WITH PremiumByPolicy AS
(
    SELECT
        PolicyID,
        SUM(WrittenPremiumChange) AS TransactionWrittenPremium
    FROM stg.PremiumTransactions
    GROUP BY PolicyID
)
INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR015',
    'PremiumTransactions',
    p.PolicyID,
    'WrittenPremiumChange',
    'Critical',
    'Sum of premium transactions does not reconcile to Policy NetWrittenPremium.'
FROM PremiumByPolicy p
JOIN stg.Policies pol
    ON p.PolicyID = pol.PolicyID
WHERE ABS
(
    p.TransactionWrittenPremium
    - pol.NetWrittenPremium
) > 0.01;
GO


-- 29. BR016 - EMAIL STANDARDIZATION
-- Email should be trimmed and lowercase.
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR016',
    'Customers',
    CustomerID,
    'Email',
    'Low',
    'Email is not trimmed and/or lowercase.'
FROM stg.Customers
WHERE Email IS NOT NULL
  AND
  (
      Email <> LTRIM(RTRIM(Email))
      OR
      Email COLLATE Latin1_General_100_BIN2
      <>
      LOWER(Email) COLLATE Latin1_General_100_BIN2
  );
GO


-- 30. BR017 - PHONE STANDARDIZATION
-- Expected format:
-- (###) ###-####
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR017',
    'Customers',
    CustomerID,
    'Phone',
    'Low',
    'Phone does not follow the expected (###) ###-#### format.'
FROM stg.Customers
WHERE Phone IS NOT NULL
  AND Phone NOT LIKE
      '([0-9][0-9][0-9]) [0-9][0-9][0-9]-[0-9][0-9][0-9][0-9]';
GO


-- 31. BR018 - EVERY POLICY MUST ORIGINATE FROM A BOUND APPROVED APPLICATION
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR018',
    'Policies',
    p.PolicyID,
    'SourceApplicationID',
    'Critical',
    'Policy does not originate from an approved and bound application.'
FROM stg.Policies p
LEFT JOIN stg.UnderwritingApplications a
    ON p.SourceApplicationID = a.ApplicationID
WHERE a.ApplicationID IS NULL
   OR a.FinalDecision <> 'Approved'
   OR a.BoundFlag <> 1;
GO


-- 32. BR019 - CLAIM CUSTOMER AND PRODUCT MUST MATCH POLICY
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR019',
    'Claims',
    c.ClaimID,
    'CustomerID/ProductID',
    'Critical',
    'Claim CustomerID or ProductID does not match the linked policy.'
FROM stg.Claims c
JOIN stg.Policies p
    ON c.PolicyID = p.PolicyID
WHERE c.CustomerID <> p.CustomerID
   OR c.ProductID <> p.ProductID;
GO


-- 33. BR020 - REPORTING DATES MUST EXIST IN DATE DIMENSION
-- Reporting dates used by the Power BI model:
-- ApplicationDate
-- EffectiveDate
-- AccountingMonthEnd
-- LossDate
--

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR020',
    'UnderwritingApplications',
    a.ApplicationID,
    'ApplicationDate',
    'Critical',
    'ApplicationDate does not exist in the Dates dimension.'
FROM stg.UnderwritingApplications a
LEFT JOIN stg.Dates d
    ON a.ApplicationDate = d.FullDate
WHERE d.FullDate IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR020',
    'Policies',
    p.PolicyID,
    'EffectiveDate',
    'Critical',
    'EffectiveDate does not exist in the Dates dimension.'
FROM stg.Policies p
LEFT JOIN stg.Dates d
    ON p.EffectiveDate = d.FullDate
WHERE d.FullDate IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR020',
    'PremiumTransactions',
    pt.PremiumRecordID,
    'AccountingMonthEnd',
    'Critical',
    'AccountingMonthEnd does not exist in the Dates dimension.'
FROM stg.PremiumTransactions pt
LEFT JOIN stg.Dates d
    ON pt.AccountingMonthEnd = d.FullDate
WHERE d.FullDate IS NULL;

INSERT INTO dq.DataQualityExceptions
(
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription
)
SELECT
    'BR020',
    'Claims',
    c.ClaimID,
    'LossDate',
    'Critical',
    'LossDate does not exist in the Dates dimension.'
FROM stg.Claims c
LEFT JOIN stg.Dates d
    ON c.LossDate = d.FullDate
WHERE d.FullDate IS NULL;
GO


-- 34. DATA QUALITY SUMMARY
-- This tells us how many issues were found by rule and severity.
--

SELECT
    RuleID,
    TableName,
    Severity,
    COUNT(*) AS IssueCount
FROM dq.DataQualityExceptions
GROUP BY
    RuleID,
    TableName,
    Severity
ORDER BY
    RuleID,
    Severity;



-- 35. TOTAL DATA QUALITY ISSUES
--

SELECT
    COUNT(*) AS TotalDQIssues
FROM dq.DataQualityExceptions;
GO


-- 36. DATA QUALITY ISSUES BY SEVERITY
--

SELECT
    Severity,
    COUNT(*) AS IssueCount
FROM dq.DataQualityExceptions
GROUP BY Severity
ORDER BY IssueCount Desc
   
   -------------------------------------------------------------UNDERSTANDING BUSINESS DATA AND PROFILING IT---------------------------------------------------------------

-- 37. PROFILE UNDERWRITING DECISIONS
-- This answers:
-- How many applications are approved, declined, referred and bound?
-- How does risk vary across those groups?
--

SELECT
    FinalDecision,
    BoundFlag,
    COUNT(*) AS ApplicationCount,
    Round(AVG(CAST(RiskScore AS decimal(10,2))),2) AS AvgRiskScore,
    Round(SUM(QuotedPremium),2) AS QuotedPremium
FROM stg.UnderwritingApplications
GROUP BY
    FinalDecision,
    BoundFlag
ORDER BY
    ApplicationCount DESC;
GO


-- 38. PROFILE CLAIMS BY STATUS AND SEVERITY
--

SELECT
    ClaimStatus,
    SeverityBand,
    COUNT(*) AS ClaimCount,
    round(SUM(InitialEstimate),2) AS TotalInitialEstimate,
    round(AVG(InitialEstimate),2) AS AvgInitialEstimate
FROM stg.Claims
GROUP BY
    ClaimStatus,
    SeverityBand
ORDER BY
    ClaimStatus,
    SeverityBand;
GO


-- 39. PROFILE UNDERWRITING NUMERIC RANGES
--

SELECT
    ROUND(MIN(CAST(RiskScore AS DECIMAL(18,2))), 2) AS MinRiskScore,
    ROUND(MAX(CAST(RiskScore AS DECIMAL(18,2))), 2) AS MaxRiskScore,
    ROUND(AVG(CAST(RiskScore AS DECIMAL(18,2))), 2) AS AvgRiskScore,

    ROUND(MIN(CAST(QuotedPremium AS DECIMAL(18,2))), 2) AS MinQuotedPremium,
    ROUND(MAX(CAST(QuotedPremium AS DECIMAL(18,2))), 2) AS MaxQuotedPremium,
    ROUND(AVG(CAST(QuotedPremium AS DECIMAL(18,2))), 2) AS AvgQuotedPremium,

    ROUND(MIN(CAST(RequestedLimit AS DECIMAL(18,2))), 2) AS MinRequestedLimit,
    ROUND(MAX(CAST(RequestedLimit AS DECIMAL(18,2))), 2) AS MaxRequestedLimit,
    ROUND(AVG(CAST(RequestedLimit AS DECIMAL(18,2))), 2) AS AvgRequestedLimit

FROM stg.UnderwritingApplications;
GO


-- 40. PROFILE CLAIM PAYMENT RANGES
--

SELECT
    MIN(PaymentAmount) AS MinPaymentAmount,
    MAX(PaymentAmount) AS MaxPaymentAmount,
    AVG(PaymentAmount) AS AvgPaymentAmount,
    SUM
    (
        CASE
            WHEN PaymentStatus = 'Issued'
            THEN PaymentAmount
            ELSE 0
        END
    ) AS TotalIssuedPayments
FROM stg.ClaimPayments;
GO


-- 41. PROFILE CLAIM FINANCIAL VALUES
--

SELECT
    MIN(InitialEstimate) AS MinInitialEstimate,
    MAX(InitialEstimate) AS MaxInitialEstimate,
    AVG(InitialEstimate) AS AvgInitialEstimate,

    MIN(SalvageRecovery) AS MinSalvageRecovery,
    MAX(SalvageRecovery) AS MaxSalvageRecovery,

    MIN(SubrogationRecovery) AS MinSubrogationRecovery,
    MAX(SubrogationRecovery) AS MaxSubrogationRecovery
FROM stg.Claims;
GO


-- 42. PROFILE POLICY STATUS
--

SELECT
    PolicyStatus,
    COUNT(*) AS PolicyCount,
    SUM(NetWrittenPremium) AS NetWrittenPremium
FROM stg.Policies
GROUP BY PolicyStatus
ORDER BY PolicyCount DESC;
GO


-- 43. PROFILE CLAIM STATUS
--

SELECT
    ClaimStatus,
    COUNT(*) AS ClaimCount
FROM stg.Claims
GROUP BY ClaimStatus
ORDER BY ClaimCount DESC;
GO


-- 44. PROFILE PAYMENT STATUS
--

SELECT
    PaymentStatus,
    COUNT(*) AS PaymentCount,
    round(SUM(PaymentAmount),2) AS PaymentAmount
FROM stg.ClaimPayments
GROUP BY PaymentStatus
ORDER BY PaymentCount DESC;
GO


-- 45. PROFILE PREMIUM TRANSACTION TYPES
--

SELECT
    TransactionType,
    COUNT(*) AS TransactionCount,
    SUM(WrittenPremiumChange) AS WrittenPremiumChange,
    SUM(EarnedPremium) AS EarnedPremium
FROM stg.PremiumTransactions
GROUP BY TransactionType
ORDER BY TransactionCount DESC;
GO


-- 47. ADDITIONAL SANITY CHECKS
-- These are additional analyst checks.
-- They are intentionally NOT added to the official BR001-BR020
-- exception count.
--

-- Bound application without bind date
SELECT *
FROM stg.UnderwritingApplications
WHERE BoundFlag = 1
  AND BindDate IS NULL;
GO

-- Unbound application with bind date
SELECT *
FROM stg.UnderwritingApplications
WHERE BoundFlag = 0
  AND BindDate IS NOT NULL;
GO

-- Bind date before decision date
SELECT *
FROM stg.UnderwritingApplications
WHERE BindDate IS NOT NULL
  AND BindDate < DecisionDate;
GO

-- Claim close date before claim open date
SELECT *
FROM stg.Claims
WHERE ClaimCloseDate IS NOT NULL
  AND ClaimCloseDate < ClaimOpenDate;
GO

-- Fault percentage outside 0-100
SELECT *
FROM stg.Claims
WHERE FaultPercent NOT BETWEEN 0 AND 100;
GO

-- Negative initial estimates
SELECT *
FROM stg.Claims
WHERE InitialEstimate < 0;
GO

-- Negative payment amounts
SELECT *
FROM stg.ClaimPayments
WHERE PaymentAmount < 0;
GO


--------------------------------------------------------------- CREATE REPORTING VIEWS -----------------------------------------------------------------------------------
-- These views are the trusted layer for Power BI.
--
-- Do NOT connect Power BI directly to raw stg tables.
--

CREATE OR ALTER VIEW rpt.vw_DimDate
AS
SELECT
    DateKey,
    FullDate,
    [Year],
    [Quarter],
    QuarterNumber,
    MonthNumber,
    MonthName,
    MonthShort,
    YearMonth,
    WeekOfYear,
    DayOfMonth,
    DayName,
    IsWeekend,
    MonthEndDate,
    FiscalYear,
    FiscalQuarter
FROM stg.Dates;
GO


-- 49. PRODUCT DIMENSION
--

CREATE OR ALTER VIEW rpt.vw_DimProduct
AS
SELECT
    ProductID,
    ProductCode,
    ProductName,
    LineOfBusiness,
    MarketSegment,
    DefaultTermMonths,
    BasePremium,
    StandardLimit,
    BaseDeductible,
    RiskTier
FROM stg.Products;
GO


-- 50. AGENT DIMENSION
--

CREATE OR ALTER VIEW rpt.vw_DimAgent
AS
SELECT
    AgentID,
    AgentName,
    AgencyName,
    Channel,
    [State],
    HireDate,
    ActiveFlag,
    LicenseNumber,
    CommissionRate
FROM stg.Agents;
GO



-- 51. UNDERWRITER DIMENSION
--

CREATE OR ALTER VIEW rpt.vw_DimUnderwriter
AS
SELECT
    UnderwriterID,
    UnderwriterName,
    Region,
    ExperienceYears,
    AuthorityLevel,
    AuthorityLimit,
    ActiveFlag
FROM stg.Underwriters;
GO


-- 52. ADJUSTER DIMENSION
--

CREATE OR ALTER VIEW rpt.vw_DimAdjuster
AS
SELECT
    AdjusterID,
    AdjusterName,
    Specialty,
    Region,
    ExperienceYears,
    ActiveFlag
FROM stg.Adjusters;
GO


-- 53. CUSTOMER DIMENSION
-- Email is standardized in the reporting layer.
--

CREATE OR ALTER VIEW rpt.vw_DimCustomer
AS
SELECT
    CustomerID,
    CustomerType,
    FirstName,
    LastName,
    BusinessName,
    DisplayName,
    DateOfBirth,
    Gender,
    MaritalStatus,
    [State],
    City,
    ZIPCode,
    CreditBand,
    RiskSegment,
    CustomerSinceDate,
Email,Phone
FROM stg.Customers;



-- 54. UNDERWRITING FACT VIEW
-- One row = one underwriting application.
--

CREATE OR ALTER VIEW rpt.vw_FactUnderwritingApplications
AS

SELECT
    a.ApplicationID,
    a.CustomerID,
    a.AgentID,
    a.ProductID,
    a.UnderwriterID,

    a.ApplicationDate,
    a.RequestedEffectiveDate,

    a.RiskScore,
    a.PriorClaimsCount,
    a.PriorLossAmount,

    a.RequestedLimit,
    a.RequestedDeductible,
    a.QuotedPremium,

    a.InitialDecision,
    a.FinalDecision,
    a.DecisionDate,

    a.DeclineReason,
    a.ReferralReason,

    a.BoundFlag,
    a.BindDate,
    a.SubmissionChannel

FROM stg.UnderwritingApplications a;
GO

-- 55. POLICY FACT VIEW
--

CREATE OR ALTER VIEW rpt.vw_FactPolicies
AS
SELECT
    p.PolicyID,
    p.PolicyNumber,
    p.PolicyTermNumber,
    p.SourceApplicationID,
    p.CustomerID,
    p.AgentID,
    p.ProductID,
    p.UnderwriterID,
    p.EffectiveDate,
    p.ExpirationDate,
    p.OriginalWrittenPremium,
    p.NetWrittenPremium,
    p.CoverageLimit,
    p.Deductible,
    p.PolicyStatus,
    p.CancellationDate,
    p.CancellationReason,
    p.RenewalIndicator,
    p.UnderwritingTier,
    p.TerritoryState

FROM stg.Policies p;
GO


-- 56. MONTHLY PREMIUM FACT VIEW
-- One row = one policy/month premium transaction.
--
CREATE OR ALTER VIEW rpt.vw_FactPremiumMonthly
AS

SELECT
    pt.PremiumRecordID,
    pt.PolicyID,
    
    p.PolicyNumber,
    p.CustomerID,
    p.AgentID,
    p.ProductID,
    p.UnderwriterID,
    p.TerritoryState,
    p.UnderwritingTier,

    pt.TransactionDate,
    pt.AccountingMonthEnd,
    pt.TransactionType,
    pt.WrittenPremiumChange,
    pt.EarnedPremium,
    pt.UnearnedPremiumEnding

FROM stg.PremiumTransactions pt

LEFT JOIN stg.Policies p
    ON pt.PolicyID = p.PolicyID;
GO



-- 57. CLAIM FACT VIEW
-- One row = one claim.
--
-- Payments are first aggregated to ClaimID.
-- Reserves are reduced to the latest reserve by ClaimID + ReserveType.
--
-- This prevents many-to-many multiplication.
--
CREATE OR ALTER VIEW rpt.vw_FactClaims
AS

WITH PaymentByClaim AS
(
    SELECT
        ClaimID,
        SUM(
            CASE
                WHEN PaymentStatus = 'Issued'
                THEN PaymentAmount
                ELSE 0
            END
        ) AS PaidLoss
    FROM stg.ClaimPayments
    GROUP BY ClaimID
),

ReserveRanked AS
(
    SELECT
        ClaimID,
        ReserveType,
        EndingReserveAmount,

        ROW_NUMBER() OVER (
            PARTITION BY ClaimID, ReserveType
            ORDER BY TransactionDate DESC, ReserveTransactionID DESC
        ) AS rn

    FROM stg.ClaimReserves
),

ReserveByClaim AS
(
    SELECT
        ClaimID,

        SUM(
            CASE
                WHEN ReserveType = 'Indemnity'
                 AND rn = 1
                THEN EndingReserveAmount
                ELSE 0
            END
        ) AS IndemnityReserve,

        SUM(
            CASE
                WHEN ReserveType = 'Expense'
                 AND rn = 1
                THEN EndingReserveAmount
                ELSE 0
            END
        ) AS ExpenseReserve,

        SUM(
            CASE
                WHEN rn = 1
                THEN EndingReserveAmount
                ELSE 0
            END
        ) AS OutstandingReserve

    FROM ReserveRanked
    GROUP BY ClaimID
)

SELECT
    c.ClaimID,
    c.ClaimNumber,
    c.PolicyID,
    c.CustomerID,
    c.ProductID,

    p.AgentID,
    p.UnderwriterID,

    c.AdjusterID,

    p.TerritoryState,
    p.UnderwritingTier,

    c.LossDate,
    c.ReportedDate,
    c.ClaimOpenDate,
    c.ClaimCloseDate,

    c.ClaimStatus,
    c.CauseOfLoss,
    c.CoverageType,

    c.CatastropheFlag,
    c.CatastropheCode,
    c.FraudFlag,
    c.LitigationFlag,

    c.InitialEstimate,
    c.SeverityBand,
    c.FaultPercent,

    c.SalvageRecovery,
    c.SubrogationRecovery,

    COALESCE(pb.PaidLoss, 0) AS PaidLoss,

    COALESCE(rb.IndemnityReserve, 0) AS IndemnityReserve,

    COALESCE(rb.ExpenseReserve, 0) AS ExpenseReserve,

    COALESCE(rb.OutstandingReserve, 0) AS OutstandingReserve,

    COALESCE(pb.PaidLoss, 0)
        + COALESCE(rb.OutstandingReserve, 0)
        - COALESCE(c.SalvageRecovery, 0)
        - COALESCE(c.SubrogationRecovery, 0)
        AS IncurredLoss,

    DATEDIFF(
        DAY,
        c.ReportedDate,
        COALESCE(
            c.ClaimCloseDate,
            CAST(GETDATE() AS date)
        )
    ) AS ClaimAgeDays

FROM stg.Claims AS c

LEFT JOIN stg.Policies AS p
    ON c.PolicyID = p.PolicyID

LEFT JOIN PaymentByClaim AS pb
    ON c.ClaimID = pb.ClaimID

LEFT JOIN ReserveByClaim AS rb
    ON c.ClaimID = rb.ClaimID;
GO


-- 58. DATA QUALITY SUMMARY VIEW
--

CREATE OR ALTER VIEW rpt.vw_DataQualitySummary
AS
SELECT
    RuleID,
    TableName,
    Severity,
    COUNT(*) AS IssueCount,
    MAX(DetectedAt) AS LastDetectedAt
FROM dq.DataQualityExceptions
GROUP BY
    RuleID,
    TableName,
    Severity;
GO


-- 59. DATA QUALITY DETAIL VIEW
--

CREATE OR ALTER VIEW rpt.vw_DataQualityExceptions
AS
SELECT
    ExceptionID,
    RuleID,
    TableName,
    RecordID,
    ColumnName,
    Severity,
    IssueDescription,
    DetectedAt
FROM dq.DataQualityExceptions;
GO



------------------------------------------------------------------KPI VIEW - EXECUTIVE SUMMARY---------------------------------------------------------------------------------------

-- This is the main SQL control table for Power BI KPI validation.
--

CREATE OR ALTER VIEW rpt.vw_KPI_Executive
AS

WITH ApplicationKPIs AS
(
    SELECT

        COUNT(*) AS TotalApplications,

        SUM(
            CASE
                WHEN FinalDecision = 'Approved'
                THEN 1
                ELSE 0
            END
        ) AS ApprovedApplications,

        SUM(
            CASE
                WHEN FinalDecision = 'Declined'
                THEN 1
                ELSE 0
            END
        ) AS DeclinedApplications,

        SUM(
            CASE
                WHEN InitialDecision = 'Referred'
                THEN 1
                ELSE 0
            END
        ) AS ReferredApplications,

        SUM(
            CASE
                WHEN BoundFlag = 1
                THEN 1
                ELSE 0
            END
        ) AS BoundApplications,

        AVG(
            CAST(RiskScore AS DECIMAL(18,2))
        ) AS AverageRiskScore,

        SUM(
            CAST(QuotedPremium AS DECIMAL(18,2))
        ) AS QuotedPremium

    FROM rpt.vw_FactUnderwritingApplications
),

PolicyKPIs AS
(
    SELECT

        COUNT(DISTINCT PolicyID) AS PolicyTermCount,

        SUM(
            CASE
                WHEN RenewalIndicator = 1
                THEN 1
                ELSE 0
            END
        ) AS RenewedPolicyTerms,

        SUM(
            CAST(NetWrittenPremium AS DECIMAL(18,2))
        ) AS PolicyNetWrittenPremium

    FROM rpt.vw_FactPolicies
),

PremiumKPIs AS
(
    SELECT

        SUM(
            CAST(WrittenPremiumChange AS DECIMAL(18,2))
        ) AS TotalWrittenPremium,

        SUM(
            CAST(EarnedPremium AS DECIMAL(18,2))
        ) AS TotalEarnedPremium

    FROM rpt.vw_FactPremiumMonthly
),

ClaimKPIs AS
(
    SELECT

        COUNT(DISTINCT ClaimID) AS ClaimCount,

        SUM(
            CAST(PaidLoss AS DECIMAL(18,2))
        ) AS PaidLoss,

        SUM(
            CAST(OutstandingReserve AS DECIMAL(18,2))
        ) AS OutstandingReserve,

        SUM(
            CAST(IncurredLoss AS DECIMAL(18,2))
        ) AS IncurredLoss,

        SUM(
            CASE
                WHEN ClaimStatus <> 'Closed'
                THEN 1
                ELSE 0
            END
        ) AS OpenClaims,

        SUM(
            CASE
                WHEN ClaimStatus = 'Closed'
                THEN 1
                ELSE 0
            END
        ) AS ClosedClaims,

        AVG(
            CAST(ClaimAgeDays AS DECIMAL(18,2))
        ) AS AverageClaimAgeDays

    FROM rpt.vw_FactClaims
)

SELECT

    -- UNDERWRITING KPIs

    a.TotalApplications,
    a.ApprovedApplications,
    a.DeclinedApplications,
    a.ReferredApplications,
    a.BoundApplications,

    CAST(
        a.ApprovedApplications * 1.0
        / NULLIF(a.TotalApplications, 0)
        AS DECIMAL(10,4)
    ) AS ApprovalRate,

    CAST(
        a.BoundApplications * 1.0
        / NULLIF(a.TotalApplications, 0)
        AS DECIMAL(10,4)
    ) AS QuoteToBindRate,

    a.AverageRiskScore,
    a.QuotedPremium,


    -- POLICY KPIs

    p.PolicyTermCount,
    p.RenewedPolicyTerms,

    CAST(
        p.RenewedPolicyTerms * 1.0
        / NULLIF(p.PolicyTermCount, 0)
        AS DECIMAL(10,4)
    ) AS RenewalMix,

    p.PolicyNetWrittenPremium,


    -- PREMIUM KPIs

    pr.TotalWrittenPremium,
    pr.TotalEarnedPremium,


    -- CLAIM KPIs

    c.ClaimCount,
    c.OpenClaims,
    c.ClosedClaims,

    CAST(
        c.ClosedClaims * 1.0
        / NULLIF(c.ClaimCount, 0)
        AS DECIMAL(10,4)
    ) AS ClosureRate,

    c.PaidLoss,
    c.OutstandingReserve,
    c.IncurredLoss,


    -- AVERAGE CLAIM COST

    CAST(
        c.IncurredLoss * 1.0
        / NULLIF(c.ClaimCount, 0)
        AS DECIMAL(18,4)
    ) AS ClaimSeverity,


    -- LOSS RATIO

    CAST(
        c.IncurredLoss * 1.0
        / NULLIF(pr.TotalEarnedPremium, 0)
        AS DECIMAL(10,4)
    ) AS LossRatio,


    -- CLAIM FREQUENCY

    CAST(
        c.ClaimCount * 1.0
        / NULLIF(p.PolicyTermCount, 0)
        AS DECIMAL(10,4)
    ) AS ClaimFrequency,


    c.AverageClaimAgeDays

FROM ApplicationKPIs a
CROSS JOIN PolicyKPIs p
CROSS JOIN PremiumKPIs pr
CROSS JOIN ClaimKPIs c;
GO


-- 62. KPI VIEW - UNDERWRITING PERFORMANCE
-- Useful for Power BI tables/charts by Product, Underwriter and Channel.
--

CREATE OR ALTER VIEW rpt.vw_KPI_UnderwritingPerformance
AS

WITH x AS
(
    SELECT
        ProductID,
        UnderwriterID,
        SubmissionChannel,

        COUNT(*) AS Applications,

        SUM
        (
            CASE
                WHEN FinalDecision = 'Approved'
                THEN 1
                ELSE 0
            END
        ) AS Approved,

        SUM
        (
            CASE
                WHEN FinalDecision = 'Declined'
                THEN 1
                ELSE 0
            END
        ) AS Declined,

        SUM
        (
            CASE
                WHEN BoundFlag = 1
                THEN 1
                ELSE 0
            END
        ) AS Bound,

        AVG(CAST(RiskScore AS decimal(18,2)))
            AS AvgRiskScore,

        SUM(QuotedPremium)
            AS QuotedPremium

    FROM rpt.vw_FactUnderwritingApplications

    GROUP BY
        ProductID,
        UnderwriterID,
        SubmissionChannel
)

SELECT

    ProductID,
    UnderwriterID,
    SubmissionChannel,

    Applications,
    Approved,
    Declined,
    Bound,
    AvgRiskScore,
    QuotedPremium,

    CAST
    (
        Approved * 1.0
        / NULLIF(Applications, 0)
        AS decimal(10,4)
    ) AS ApprovalRate,

    CAST
    (
        Bound * 1.0
        / NULLIF(Applications, 0)
        AS decimal(10,4)
    ) AS QuoteToBindRate,

    DENSE_RANK()
    OVER
    (
        PARTITION BY ProductID
        ORDER BY
            Bound * 1.0
            / NULLIF(Applications, 0) DESC
    ) AS BindRateRankWithinProduct

FROM x;
GO


-- 63. KPI VIEW - CLAIMS BY PRODUCT
--

CREATE OR ALTER VIEW rpt.vw_KPI_ClaimsByProduct
AS

WITH ClaimsByProduct AS
(
    SELECT
        ProductID,

        COUNT(DISTINCT ClaimID)
            AS ClaimCount,

        SUM(PaidLoss)
            AS PaidLoss,

        SUM(OutstandingReserve)
            AS OutstandingReserve,

        SUM(IncurredLoss)
            AS IncurredLoss,

        AVG(IncurredLoss)
            AS ClaimSeverity,

        SUM
        (
            CASE
                WHEN CatastropheFlag = 1
                THEN IncurredLoss
                ELSE 0
            END
        ) AS CatastropheIncurredLoss,

        SUM
        (
            CASE
                WHEN FraudFlag = 1
                THEN 1
                ELSE 0
            END
        ) AS FraudFlaggedClaims,

        SUM
        (
            CASE
                WHEN FraudFlag = 1
                THEN IncurredLoss
                ELSE 0
            END
        ) AS FraudFlaggedLoss,

        SUM
        (
            CASE
                WHEN LitigationFlag = 1
                THEN 1
                ELSE 0
            END
        ) AS LitigatedClaims,

        SUM
        (
            CASE
                WHEN LitigationFlag = 1
                THEN IncurredLoss
                ELSE 0
            END
        ) AS LitigatedLoss

    FROM rpt.vw_FactClaims
    GROUP BY ProductID
),

PremiumByProduct AS
(
    SELECT
        ProductID,

        SUM(WrittenPremiumChange)
            AS WrittenPremium,

        SUM(EarnedPremium)
            AS EarnedPremium

    FROM rpt.vw_FactPremiumMonthly

    GROUP BY ProductID
),

PoliciesByProduct AS
(
    SELECT
        ProductID,
        COUNT(DISTINCT PolicyID)
            AS PolicyTermCount

    FROM rpt.vw_FactPolicies
  
    GROUP BY ProductID
)

SELECT

    p.ProductID,

    p.WrittenPremium,
    p.EarnedPremium,

    COALESCE(c.ClaimCount, 0)
        AS ClaimCount,

    COALESCE(c.PaidLoss, 0)
        AS PaidLoss,

    COALESCE(c.OutstandingReserve, 0)
        AS OutstandingReserve,

    COALESCE(c.IncurredLoss, 0)
        AS IncurredLoss,

    c.ClaimSeverity,

    COALESCE(c.CatastropheIncurredLoss, 0)
        AS CatastropheIncurredLoss,

    COALESCE(c.FraudFlaggedClaims, 0)
        AS FraudFlaggedClaims,

    COALESCE(c.FraudFlaggedLoss, 0)
        AS FraudFlaggedLoss,

    COALESCE(c.LitigatedClaims, 0)
        AS LitigatedClaims,

    COALESCE(c.LitigatedLoss, 0)
        AS LitigatedLoss,

    COALESCE(pp.PolicyTermCount, 0)
        AS PolicyTermCount,

    CAST
    (
        COALESCE(c.IncurredLoss, 0) * 1.0
        / NULLIF(p.EarnedPremium, 0)
        AS decimal(10,4)
    ) AS LossRatio,

    CAST
    (
        COALESCE(c.ClaimCount, 0) * 1.0
        / NULLIF(pp.PolicyTermCount, 0)
        AS decimal(10,4)
    ) AS ClaimFrequency,

    CAST
    (
        COALESCE(c.IncurredLoss, 0) * 1.0
        / NULLIF(c.ClaimCount, 0)
        AS decimal(18,4)
    ) AS ClaimSeverityCalculated

FROM PremiumByProduct p

LEFT JOIN ClaimsByProduct c
    ON p.ProductID = c.ProductID

LEFT JOIN PoliciesByProduct pp
    ON p.ProductID = pp.ProductID;
GO


-- 64. KPI VIEW - POLICY PERFORMANCE
--

CREATE OR ALTER VIEW rpt.vw_KPI_PolicyPerformance
AS
SELECT
    ProductID,
    TerritoryState,
    PolicyStatus,

    COUNT(DISTINCT PolicyID)
        AS PolicyTermCount,

    SUM(NetWrittenPremium)
        AS NetWrittenPremium,

    SUM
    (
        CASE
            WHEN RenewalIndicator = 1
            THEN 1
            ELSE 0
        END
    ) AS RenewedPolicyTerms,

    SUM
    (
        CASE
            WHEN PolicyStatus = 'Cancelled'
            THEN 1
            ELSE 0
        END
    ) AS CancelledPolicyTerms

FROM rpt.vw_FactPolicies



GROUP BY
    ProductID,
    TerritoryState,
    PolicyStatus;
GO


-- 65. KPI VIEW - MONTHLY TREND
-- Separate aggregations are used so different fact grains
-- do not multiply each other.
--

CREATE OR ALTER VIEW rpt.vw_KPI_MonthlyTrend
AS

WITH ClaimsMonthly AS
(
    SELECT
        DATEFROMPARTS
        (
            YEAR(LossDate),
            MONTH(LossDate),
            1
        ) AS ReportMonth,

        COUNT(DISTINCT ClaimID)
            AS ClaimCount,

        SUM(IncurredLoss)
            AS IncurredLoss

    FROM rpt.vw_FactClaims


    GROUP BY
        DATEFROMPARTS
        (
            YEAR(LossDate),
            MONTH(LossDate),
            1
        )
),

PremiumMonthly AS
(
    SELECT
        DATEFROMPARTS
        (
            YEAR(AccountingMonthEnd),
            MONTH(AccountingMonthEnd),
            1
        ) AS ReportMonth,

        SUM(WrittenPremiumChange)
            AS WrittenPremium,

        SUM(EarnedPremium)
            AS EarnedPremium

    FROM rpt.vw_FactPremiumMonthly



    GROUP BY
        DATEFROMPARTS
        (
            YEAR(AccountingMonthEnd),
            MONTH(AccountingMonthEnd),
            1
        )
),

ApplicationsMonthly AS
(
    SELECT
        DATEFROMPARTS
        (
            YEAR(ApplicationDate),
            MONTH(ApplicationDate),
            1
        ) AS ReportMonth,

        COUNT(*) AS Applications,

        SUM
        (
            CASE
                WHEN BoundFlag = 1
                THEN 1
                ELSE 0
            END
        ) AS BoundApplications

    FROM rpt.vw_FactUnderwritingApplications

    

    GROUP BY
        DATEFROMPARTS
        (
            YEAR(ApplicationDate),
            MONTH(ApplicationDate),
            1
        )
),

Combined AS
(
    SELECT
        COALESCE
        (
            c.ReportMonth,
            p.ReportMonth,
            a.ReportMonth
        ) AS ReportMonth,

        COALESCE(c.ClaimCount, 0)
            AS ClaimCount,

        COALESCE(c.IncurredLoss, 0)
            AS IncurredLoss,

        COALESCE(p.WrittenPremium, 0)
            AS WrittenPremium,

        COALESCE(p.EarnedPremium, 0)
            AS EarnedPremium,

        COALESCE(a.Applications, 0)
            AS Applications,

        COALESCE(a.BoundApplications, 0)
            AS BoundApplications

    FROM ClaimsMonthly c

    FULL OUTER JOIN PremiumMonthly p
        ON c.ReportMonth = p.ReportMonth

    FULL OUTER JOIN ApplicationsMonthly a
        ON COALESCE(c.ReportMonth, p.ReportMonth)
           = a.ReportMonth
)

SELECT

    ReportMonth,
    ClaimCount,
    IncurredLoss,
    WrittenPremium,
    EarnedPremium,
    Applications,
    BoundApplications,

    CAST
    (
        IncurredLoss * 1.0
        / NULLIF(EarnedPremium, 0)
        AS decimal(10,4)
    ) AS LossRatio,

    SUM(IncurredLoss)
    OVER
    (
        ORDER BY ReportMonth
        ROWS BETWEEN 11 PRECEDING AND CURRENT ROW
    ) AS Rolling12MIncurredLoss

FROM Combined;
GO


-- 66. CONTROL TOTALS
-- These are the numbers you will later compare against Power BI.
--

SELECT
    'Customers' AS Metric,
    COUNT(*) AS Value
FROM rpt.vw_DimCustomer

UNION ALL

SELECT
    'Applications',
    COUNT(*)
FROM rpt.vw_FactUnderwritingApplications

UNION ALL

SELECT
    'Policies',
    COUNT(*)
FROM rpt.vw_FactPolicies

UNION ALL

SELECT
    'PremiumRows',
    COUNT(*)
FROM rpt.vw_FactPremiumMonthly

UNION ALL

SELECT
    'Claims',
    COUNT(*)
FROM rpt.vw_FactClaims;
GO


-- 67. EXECUTIVE KPI CONTROL TOTAL
-- Run this before Power BI.
--

SELECT *
FROM rpt.vw_KPI_Executive;
GO


-- 68. UNDERWRITING KPI CONTROL
--

SELECT *
FROM rpt.vw_KPI_UnderwritingPerformance
ORDER BY
    ProductID,
    BindRateRankWithinProduct;
GO


-- 69. CLAIM KPI CONTROL
--

SELECT *
FROM rpt.vw_KPI_ClaimsByProduct
ORDER BY IncurredLoss DESC;
GO


-- 70. POLICY KPI CONTROL
--

SELECT *
FROM rpt.vw_KPI_PolicyPerformance
ORDER BY
    ProductID,
    TerritoryState,
    PolicyStatus;
GO


-- 71. MONTHLY KPI CONTROL
--

SELECT *
FROM rpt.vw_KPI_MonthlyTrend
ORDER BY ReportMonth;
GO


-- 72. PREMIUM RECONCILIATION
-- Policy-level control total:
-- Sum of detailed WrittenPremiumChange
-- must equal Policy NetWrittenPremium.
--

SELECT
    p.PolicyID,
    p.NetWrittenPremium,

    SUM(pt.WrittenPremiumChange)
        AS TransactionWrittenPremium,

    SUM(pt.WrittenPremiumChange)
        - p.NetWrittenPremium
        AS Difference

FROM stg.Policies p

JOIN stg.PremiumTransactions pt
    ON p.PolicyID = pt.PolicyID

GROUP BY
    p.PolicyID,
    p.NetWrittenPremium

HAVING
    ABS
    (
        SUM(pt.WrittenPremiumChange)
        - p.NetWrittenPremium
    ) > 0.01

ORDER BY
    ABS
    (
        SUM(pt.WrittenPremiumChange)
        - p.NetWrittenPremium
    ) DESC;
GO


-- 73. PREMIUM RECONCILIATION SUMMARY
--

SELECT
    COUNT(*) AS PoliciesWithPremiumDifferences,

    SUM
    (
        ABS
        (
            TransactionWrittenPremium
            - NetWrittenPremium
        )
    ) AS TotalAbsoluteDifference

FROM
(
    SELECT
        p.PolicyID,
        p.NetWrittenPremium,
        SUM(pt.WrittenPremiumChange)
            AS TransactionWrittenPremium

    FROM stg.Policies p

    JOIN stg.PremiumTransactions pt
        ON p.PolicyID = pt.PolicyID

    GROUP BY
        p.PolicyID,
        p.NetWrittenPremium

    HAVING
        ABS
        (
            SUM(pt.WrittenPremiumChange)
            - p.NetWrittenPremium
        ) > 0.01
) x;
GO


-- 74. CLAIM PAYMENT RECONCILIATION
-- Source issued payments must equal PaidLoss in the claim reporting view.
--

WITH SourcePayments AS
(
    SELECT
        ClaimID,

        SUM
        (
            CASE
                WHEN PaymentStatus = 'Issued'
                THEN PaymentAmount
                ELSE 0
            END
        ) AS SourcePaidLoss

    FROM stg.ClaimPayments

    GROUP BY ClaimID
)

SELECT
    c.ClaimID,

    sp.SourcePaidLoss,

    c.PaidLoss,

    c.PaidLoss
    - sp.SourcePaidLoss AS Difference

FROM rpt.vw_FactClaims c

JOIN SourcePayments sp
    ON c.ClaimID = sp.ClaimID

WHERE ABS
(
    c.PaidLoss
    - sp.SourcePaidLoss
) > 0.01;
GO


-- 75. SOURCE TO REPORT ROW COUNT RECONCILIATION
-- Reporting views should preserve source rows.
-- Bad records are flagged, not deleted.
--

SELECT
    'UnderwritingApplications' AS Entity,

    (
        SELECT COUNT(*)
        FROM stg.UnderwritingApplications
    ) AS SourceRows,

    (
        SELECT COUNT(*)
        FROM rpt.vw_FactUnderwritingApplications
    ) AS ReportRows,

    (
        SELECT COUNT(*)
        FROM stg.UnderwritingApplications
    )
    -
    (
        SELECT COUNT(*)
        FROM rpt.vw_FactUnderwritingApplications
    ) AS Difference

UNION ALL

SELECT
    'Policies',

    (
        SELECT COUNT(*)
        FROM stg.Policies
    ),

    (
        SELECT COUNT(*)
        FROM rpt.vw_FactPolicies
    ),

    (
        SELECT COUNT(*)
        FROM stg.Policies
    )
    -
    (
        SELECT COUNT(*)
        FROM rpt.vw_FactPolicies
    )

UNION ALL

SELECT
    'PremiumTransactions',

    (
        SELECT COUNT(*)
        FROM stg.PremiumTransactions
    ),

    (
        SELECT COUNT(*)
        FROM rpt.vw_FactPremiumMonthly
    ),

    (
        SELECT COUNT(*)
        FROM stg.PremiumTransactions
    )
    -
    (
        SELECT COUNT(*)
        FROM rpt.vw_FactPremiumMonthly
    )

UNION ALL

SELECT
    'Claims',

    (
        SELECT COUNT(*)
        FROM stg.Claims
    ),

    (
        SELECT COUNT(*)
        FROM rpt.vw_FactClaims
    ),

    (
        SELECT COUNT(*)
        FROM stg.Claims
    )
    -
    (
        SELECT COUNT(*)
        FROM rpt.vw_FactClaims
    );
GO


-- 76. REPORTING VIEW ROW COUNTS
-- Final technical check that the reporting views are populated.
--

SELECT
    'DimDate' AS ViewName,
    COUNT(*) AS RowCounts
FROM rpt.vw_DimDate

UNION ALL

SELECT
    'DimProduct',
    COUNT(*)
FROM rpt.vw_DimProduct

UNION ALL

SELECT
    'DimAgent',
    COUNT(*)
FROM rpt.vw_DimAgent

UNION ALL

SELECT
    'DimUnderwriter',
    COUNT(*)
FROM rpt.vw_DimUnderwriter

UNION ALL

SELECT
    'DimAdjuster',
    COUNT(*)
FROM rpt.vw_DimAdjuster

UNION ALL

SELECT
    'DimCustomer',
    COUNT(*)
FROM rpt.vw_DimCustomer

UNION ALL

SELECT
    'FactUnderwritingApplications',
    COUNT(*)
FROM rpt.vw_FactUnderwritingApplications

UNION ALL

SELECT
    'FactPolicies',
    COUNT(*)
FROM rpt.vw_FactPolicies

UNION ALL

SELECT
    'FactPremiumMonthly',
    COUNT(*)
FROM rpt.vw_FactPremiumMonthly

UNION ALL

SELECT
    'FactClaims',
    COUNT(*)
FROM rpt.vw_FactClaims

UNION ALL

SELECT
    'DataQualityExceptions',
    COUNT(*)
FROM rpt.vw_DataQualityExceptions;
GO


-- 77. FINAL DATA QUALITY CHECK
--

SELECT
    Severity,
    COUNT(*) AS IssueCount
FROM dq.DataQualityExceptions
GROUP BY Severity
ORDER BY
    CASE Severity
        WHEN 'Critical' THEN 1
        WHEN 'High' THEN 2
        WHEN 'Medium' THEN 3
        WHEN 'Low' THEN 4
        ELSE 5
    END;
GO


--

-- 79. CREATE MONTHLY CLAIM REPORT PROCEDURE
-- This is reusable reporting logic.
--

CREATE OR ALTER PROCEDURE rpt.usp_MonthlyClaimsReport
    @StartDate date,
    @EndDate date
AS
BEGIN

    SET NOCOUNT ON;

    SELECT

        DATEFROMPARTS
        (
            YEAR(LossDate),
            MONTH(LossDate),
            1
        ) AS LossMonth,

        ProductID,

        COUNT(DISTINCT ClaimID)
            AS ClaimCount,

        SUM(PaidLoss)
            AS PaidLoss,

        SUM(OutstandingReserve)
            AS OutstandingReserve,

        SUM(IncurredLoss)
            AS IncurredLoss,

        AVG
        (
            CAST(ClaimAgeDays AS decimal(18,2))
        ) AS AverageClaimAgeDays

    FROM rpt.vw_FactClaims

    WHERE LossDate >= @StartDate
      AND LossDate < DATEADD(DAY, 1, @EndDate)
     
    GROUP BY

        DATEFROMPARTS
        (
            YEAR(LossDate),
            MONTH(LossDate),
            1
        ),

        ProductID

    ORDER BY
        LossMonth,
        ProductID;

END;
GO


-- 80. CREATE UNDERWRITING PERFORMANCE PROCEDURE
--

CREATE OR ALTER PROCEDURE rpt.usp_UnderwritingPerformance
    @StartDate date,
    @EndDate date
AS
BEGIN

    SET NOCOUNT ON;

    SELECT

        ProductID,
        UnderwriterID,

        COUNT(*) AS Applications,

        SUM
        (
            CASE
                WHEN FinalDecision = 'Approved'
                THEN 1
                ELSE 0
            END
        ) AS Approved,

        SUM
        (
            CASE
                WHEN FinalDecision = 'Declined'
                THEN 1
                ELSE 0
            END
        ) AS Declined,

        SUM
        (
            CASE
                WHEN BoundFlag = 1
                THEN 1
                ELSE 0
            END
        ) AS Bound,

        AVG
        (
            CAST(RiskScore AS decimal(18,2))
        ) AS AverageRiskScore,

        SUM(QuotedPremium)
            AS QuotedPremium,

        CAST
        (
            SUM
            (
                CASE
                    WHEN FinalDecision = 'Approved'
                    THEN 1
                    ELSE 0
                END
            ) * 1.0
            / NULLIF(COUNT(*), 0)
            AS decimal(10,4)
        ) AS ApprovalRate,

        CAST
        (
            SUM
            (
                CASE
                    WHEN BoundFlag = 1
                    THEN 1
                    ELSE 0
                END
            ) * 1.0
            / NULLIF(COUNT(*), 0)
            AS decimal(10,4)
        ) AS QuoteToBindRate

    FROM rpt.vw_FactUnderwritingApplications

    WHERE ApplicationDate >= @StartDate
      AND ApplicationDate < DATEADD(DAY, 1, @EndDate)
     

    GROUP BY
        ProductID,
        UnderwriterID

    ORDER BY
        ProductID,
        UnderwriterID;

END;
GO


-- 81. TEST THE STORED PROCEDURES
--

EXEC rpt.usp_MonthlyClaimsReport
    @StartDate = '2025-01-01',
    @EndDate = '2025-12-31';
GO

EXEC rpt.usp_UnderwritingPerformance
    @StartDate = '2025-01-01',
    @EndDate = '2025-12-31';
GO


-- 82. FINAL EXECUTIVE CONTROL TOTAL
-- SAVE THIS RESULT.
-- These are the SQL values Power BI must reconcile to.
--

SELECT *
FROM rpt.vw_KPI_Executive;
GO


-- 83. FINAL DQ CONTROL TOTAL
--

SELECT
    COUNT(*) AS TotalDQIssues,

    SUM
    (
        CASE
            WHEN Severity = 'Critical'
            THEN 1
            ELSE 0
        END
    ) AS CriticalIssues,

    SUM
    (
        CASE
            WHEN Severity = 'High'
            THEN 1
            ELSE 0
        END
    ) AS HighIssues,

    SUM
    (
        CASE
            WHEN Severity = 'Medium'
            THEN 1
            ELSE 0
        END
    ) AS MediumIssues,

    SUM
    (
        CASE
            WHEN Severity = 'Low'
            THEN 1
            ELSE 0
        END
    ) AS LowIssues

FROM dq.DataQualityExceptions;
GO
```
