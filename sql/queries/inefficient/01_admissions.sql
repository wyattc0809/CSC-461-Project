/* INEFFICIENT 01 - admission events (inpatient + emergency) since 2016
   Anti-patterns:
     - SELECT *: copies all 11 columns when 3 are used downstream
     - YEAR(START) >= 2016: a function on the column, so the index can't be seeked (non-SARGable)
     - dbo.fn_is_admission(ENCOUNTERCLASS, ...): the admission rule lives in a scalar UDF
       that runs its own lookup query per row and can't be inlined (see 04_functions.sql),
       so the filtered index on admissions can't be matched either
     - no index on the output table
*/
USE SyntheaHealth;
DROP TABLE IF EXISTS slow.admissions;

SELECT *
INTO slow.admissions
FROM clin.encounters
WHERE YEAR(START) >= 2016
  AND dbo.fn_is_admission(ENCOUNTERCLASS, CAST(START AS DATE)) = 1;
