/* EFFICIENT 03 - prior utilization features per snapshot
   Fixes:
     - one CROSS APPLY per snapshot: a single range seek on the clustered index
       (PATIENT, START) reads only that patient's encounters from the past year,
       and conditional aggregation computes all four features from that one read
     - native UNIQUEIDENTIFIER = UNIQUEIDENTIFIER comparison, no conversion
     - a half-open date range [snapshot - 365d, snapshot) is SARGable and is
       logically identical to DATEDIFF(...) BETWEEN 1 AND 365
     - MAX() instead of TOP 1 ... ORDER BY
     - OPTION (LOOP JOIN): without it the optimizer turns the APPLY into a many-to-many
       merge join on PATIENT that pairs every snapshot with every encounter of that
       patient (~7M pairs through a tempdb worktable, ~35 s of CPU)
*/
USE SyntheaHealth;
DROP TABLE IF EXISTS fast.utilization;

SELECT
    s.patient_id,
    s.snapshot_date,
    u.prior_admits_365,
    u.prior_ed_90,
    u.prior_visits_365,
    DATEDIFF(DAY, u.last_admit, s.snapshot_date) AS days_since_last_admit
INTO fast.utilization
FROM fast.snapshots s
CROSS APPLY (
    -- T-SQL doesn't allow an outer column (s.snapshot_date) inside an aggregate, so
    -- the 90-day test is evaluated per row in the inner query and only counted here.
    SELECT
        COUNT(CASE WHEN e.is_admit = 1 THEN 1 END)                                 AS prior_admits_365,
        COUNT(CASE WHEN e.is_ed_90 = 1 THEN 1 END)                                 AS prior_ed_90,
        COUNT(*)                                                                   AS prior_visits_365,
        MAX(CASE WHEN e.is_admit = 1 THEN e.START END)                             AS last_admit
    FROM (
        SELECT enc.START,
               CASE WHEN enc.ENCOUNTERCLASS IN ('inpatient', 'emergency') THEN 1 END AS is_admit,
               CASE WHEN enc.ENCOUNTERCLASS = 'emergency'
                     AND enc.START >= DATEADD(DAY, -90, s.snapshot_date) THEN 1 END AS is_ed_90
        FROM clin.encounters enc
        WHERE enc.PATIENT = s.patient_id
          AND enc.START  >= DATEADD(DAY, -365, s.snapshot_date)
          AND enc.START  <  s.snapshot_date
    ) e
) u
OPTION (LOOP JOIN);

CREATE CLUSTERED INDEX cx ON fast.utilization (patient_id, snapshot_date);
