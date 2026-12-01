/* INEFFICIENT 03 - prior utilization features per snapshot
   Anti-patterns:
     - four correlated subqueries: clin.encounters is probed 4x per snapshot row (~113K rows)
     - patient_id is stored as NVARCHAR(36) (from 02), so every probe has to convert it
       back to UNIQUEIDENTIFIER before it can be compared with e.PATIENT
     - dbo.fn_days_between(e.START, ...) BETWEEN: a function on START, so the date part of
       the (PATIENT, START) index can't be seeked; every probe reads ALL of the patient's
       encounters and filters them one by one
     - and that function is a scalar UDF that can't be inlined (see 04_functions.sql):
       it is invoked separately for every encounter row every probe touches (~30M calls)
       and forces the whole query onto a single thread
     - "is it an admission?" goes through dbo.fn_is_admission, another non-inlinable UDF
       that runs its own lookup query against dbo.encounter_class_rules on every call
     - TOP 1 ... ORDER BY inside a subquery when MAX() would do
   Runtime note: an earlier version also wrapped e.PATIENT in CONVERT(NVARCHAR(36), ...).
   That turned every probe into a scan of all ~77K encounters (~35 billion row checks,
   hours per run). Converting the snapshot side instead keeps the patient seek.
*/
USE SyntheaHealth;
DROP TABLE IF EXISTS slow.utilization;

SELECT
    s.patient_id,
    s.snapshot_date,
    (SELECT COUNT(*)
       FROM clin.encounters e
      WHERE e.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND dbo.fn_days_between(e.START, s.snapshot_date) BETWEEN 1 AND 365
        AND dbo.fn_is_admission(e.ENCOUNTERCLASS, s.snapshot_date) = 1)           AS prior_admits_365,
    (SELECT COUNT(*)
       FROM clin.encounters e
      WHERE e.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND dbo.fn_days_between(e.START, s.snapshot_date) BETWEEN 1 AND 90
        AND e.ENCOUNTERCLASS = 'emergency')                           AS prior_ed_90,
    (SELECT COUNT(*)
       FROM clin.encounters e
      WHERE e.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND dbo.fn_days_between(e.START, s.snapshot_date) BETWEEN 1 AND 365) AS prior_visits_365,
    (SELECT TOP 1 dbo.fn_days_between(e.START, s.snapshot_date)
       FROM clin.encounters e
      WHERE e.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND dbo.fn_days_between(e.START, s.snapshot_date) BETWEEN 1 AND 365
        AND dbo.fn_is_admission(e.ENCOUNTERCLASS, s.snapshot_date) = 1
      ORDER BY e.START DESC)                                          AS days_since_last_admit
INTO slow.utilization
FROM slow.snapshots s;
