/* EFFICIENT 04 - clinical state at each snapshot
   Fixes:
     - one CROSS APPLY per feature: each is a range seek on the (PATIENT, START) clustered
       index that reads only that patient's rows started before the snapshot
     - (STOP IS NULL OR STOP > x) instead of ISNULL(STOP, ...) keeps the column bare
     - CAST(START AS DATE) <= d rewritten as START < d + 1 day (same meaning, SARGable)
     - BMI: readings are first reduced to one row per (patient, day) holding the highest
       value, which is exactly what "ORDER BY DATE DESC, VALUE DESC" picks. The TOP 1 lookup
       then reads the index in order, with no sort per snapshot (113K tiny sorts cost
       ~40 s of CPU in the previous version)
     - VALUE_NUM was parsed once at load time (02_clin_tables.sql)
     - OPTION (LOOP JOIN): keeps the optimizer from turning the APPLYs into many-to-many
       merge joins that pair every snapshot with every row of the patient
*/
USE SyntheaHealth;
DROP TABLE IF EXISTS fast.clinical;
DROP TABLE IF EXISTS #bmi;

SELECT PATIENT, DATE, MAX(VALUE_NUM) AS bmi
INTO #bmi
FROM clin.observations
WHERE CODE = '39156-5'                                        -- LOINC: Body mass index
GROUP BY PATIENT, DATE;

CREATE UNIQUE CLUSTERED INDEX cx ON #bmi (PATIENT, DATE);

SELECT s.patient_id, s.snapshot_date, cond.active_conditions, meds.active_meds, bmi.latest_bmi
INTO fast.clinical
FROM fast.snapshots s
CROSS APPLY (
    SELECT COUNT(*) AS active_conditions
    FROM clin.conditions c
    WHERE c.PATIENT = s.patient_id
      AND c.START  <= s.snapshot_date
      AND (c.STOP IS NULL OR c.STOP > s.snapshot_date)
) cond
CROSS APPLY (
    SELECT COUNT(*) AS active_meds
    FROM clin.medications m
    WHERE m.PATIENT = s.patient_id
      AND m.START  <  CAST(DATEADD(DAY, 1, s.snapshot_date) AS DATETIME2(0))
      AND (m.STOP IS NULL OR m.STOP >= CAST(DATEADD(DAY, 1, s.snapshot_date) AS DATETIME2(0)))
) meds
OUTER APPLY (
    SELECT TOP 1 b.bmi AS latest_bmi
    FROM #bmi b
    WHERE b.PATIENT = s.patient_id
      AND b.DATE    < s.snapshot_date
    ORDER BY b.DATE DESC
) bmi
OPTION (LOOP JOIN);

DROP TABLE #bmi;

CREATE CLUSTERED INDEX cx ON fast.clinical (patient_id, snapshot_date);
