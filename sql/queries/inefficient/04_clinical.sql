/* INEFFICIENT 04 - clinical state at each snapshot
   Anti-patterns:
     - correlated subqueries again (3 probes per snapshot row)
     - patient_id stored as NVARCHAR(36), converted back on every probe
     - "is it active on this date?" goes through dbo.fn_is_active(START, STOP, date), a
       scalar UDF that can't be inlined (see 04_functions.sql): each probe reads all of the
       patient's rows, calls the function once per row (~11M calls), and the whole query
       runs on a single thread
     - TRY_CAST(VALUE ...) parses text on every row, every run, instead of once at load,
       and ordering by it forces a sort instead of reading the index in order
       (careful: casting through FLOAT here would change rounding and break equivalence)
   Runtime note: an earlier version wrapped the PATIENT columns in CONVERT(NVARCHAR(36), ...)
   and the code in RTRIM(o.CODE) = N'39156-5'. That scanned all ~957K observations for
   every snapshot row (hours per run). The anti-patterns above keep it clearly slower
   than the efficient version without making it unrunnable.
*/
USE SyntheaHealth;
DROP TABLE IF EXISTS slow.clinical;

SELECT
    s.patient_id,
    s.snapshot_date,
    (SELECT COUNT(*)
       FROM clin.conditions c
      WHERE c.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND dbo.fn_is_active(c.START, c.STOP, s.snapshot_date) = 1)          AS active_conditions,
    (SELECT COUNT(*)
       FROM clin.medications m
      WHERE m.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND dbo.fn_is_active(m.START, m.STOP, s.snapshot_date) = 1)          AS active_meds,
    (SELECT TOP 1 TRY_CAST(o.VALUE AS DECIMAL(10,2))
       FROM clin.observations o
      WHERE o.CODE = '39156-5'                               -- LOINC: Body mass index
        AND o.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)
        AND o.DATE < s.snapshot_date
      ORDER BY o.DATE DESC, TRY_CAST(o.VALUE AS DECIMAL(10,2)) DESC)        AS latest_bmi
INTO slow.clinical
FROM slow.snapshots s;
