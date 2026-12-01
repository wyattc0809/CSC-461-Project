/* =============================================================================
   04_functions.sql
   "Old" scalar UDFs, the kind real codebases are full of: small helpers that wrap
   one line of date logic. Only the inefficient pipeline calls them, once per row.

   Each one defaults @as_of to today with GETDATE(), a common legacy convenience.
   Referencing GETDATE() makes a function ineligible for scalar UDF inlining
   (SQL Server 2019+), so even at compatibility level 160 every call is a separate
   function invocation, and any query that calls one runs on a single thread.
   sys.sql_modules.is_inlineable = 0 confirms it.

   The pipeline always passes @as_of, so the GETDATE() default never changes a result.
   ========================================================================== */
USE SyntheaHealth;
GO

-- Age in whole years on @as_of.
CREATE OR ALTER FUNCTION dbo.fn_age_years (@birth DATE, @as_of DATE)
RETURNS INT
AS
BEGIN
    IF @as_of IS NULL SET @as_of = CAST(GETDATE() AS DATE);
    DECLARE @age INT = DATEDIFF(YEAR, @birth, @as_of);
    IF DATEADD(YEAR, @age, @birth) > @as_of
        SET @age = @age - 1;
    RETURN @age;
END;
GO

-- Calendar days from @from to @as_of (same result as DATEDIFF(DAY, @from, @as_of)).
CREATE OR ALTER FUNCTION dbo.fn_days_between (@from DATETIME2(0), @as_of DATE)
RETURNS INT
AS
BEGIN
    IF @as_of IS NULL SET @as_of = CAST(GETDATE() AS DATE);
    RETURN DATEDIFF(DAY, @from, @as_of);
END;
GO

-- Business rule kept in a table: which encounter classes count as an admission, with an
-- effective date so the definition can change over time. Only the inefficient SQL uses it,
-- through dbo.fn_is_admission; the efficient SQL writes IN ('inpatient', 'emergency').
-- Every rule is effective from 1900, so both give the same answer for all of the data.
DROP TABLE IF EXISTS dbo.encounter_class_rules;
CREATE TABLE dbo.encounter_class_rules (
    encounter_class     VARCHAR(20) NOT NULL,
    effective_from      DATE        NOT NULL,
    counts_as_admission BIT         NOT NULL,
    CONSTRAINT pk_encounter_class_rules PRIMARY KEY (encounter_class, effective_from)
);
INSERT INTO dbo.encounter_class_rules (encounter_class, effective_from, counts_as_admission) VALUES
    ('inpatient',  '1900-01-01', 1), ('emergency',  '1900-01-01', 1),
    ('ambulatory', '1900-01-01', 0), ('wellness',   '1900-01-01', 0),
    ('outpatient', '1900-01-01', 0), ('urgentcare', '1900-01-01', 0),
    ('home',       '1900-01-01', 0), ('hospice',    '1900-01-01', 0),
    ('virtual',    '1900-01-01', 0), ('snf',        '1900-01-01', 0);
GO

-- 1 if @class counts as an admission under the rule in effect on @as_of, else 0.
-- Each call runs its own lookup query against dbo.encounter_class_rules.
CREATE OR ALTER FUNCTION dbo.fn_is_admission (@class VARCHAR(20), @as_of DATE)
RETURNS BIT
AS
BEGIN
    IF @as_of IS NULL SET @as_of = CAST(GETDATE() AS DATE);
    DECLARE @result BIT = 0;
    SELECT TOP 1 @result = counts_as_admission
    FROM dbo.encounter_class_rules
    WHERE encounter_class = @class
      AND effective_from <= @as_of
    ORDER BY effective_from DESC;
    RETURN @result;
END;
GO

-- 1 if something that started at @start and stopped at @stop (NULL = still going)
-- is active on the date @as_of; compares calendar dates, ignoring time of day.
CREATE OR ALTER FUNCTION dbo.fn_is_active (@start DATETIME2(0), @stop DATETIME2(0), @as_of DATE)
RETURNS BIT
AS
BEGIN
    IF @as_of IS NULL SET @as_of = CAST(GETDATE() AS DATE);
    IF CAST(@start AS DATE) <= @as_of
       AND (@stop IS NULL OR CAST(@stop AS DATE) > @as_of)
        RETURN 1;
    RETURN 0;
END;
GO
