# CSC-461-Project

Efficient T-SQL querying for a healthcare admissions pipeline.

The same admission-rate model is fed by two folders of SQL that produce **identical
training data**: one written with common anti-patterns, one written efficiently. The
model results match exactly. Only the query cost differs: time, CPU, page reads and
lines of SQL.

**Result:** across 5 warm-cache runs, the efficient SQL builds the same 113,603-row
training set about **30x faster** (97.4 s → 3.3 s), and both models score identically.
See [Final results](#final-results) and [results/report.md](results/report.md).

## How it fits together

```
Synthea CSVs ──BULK INSERT──► stg.* ──typed load──► clin.*  (shared by both variants)
                                                       │
                     ┌─────────────────────────────────┴─────────────────────────────┐
     sql/queries/inefficient/01..06.sql                          sql/queries/efficient/01..06.sql
                     │  (writes slow.*)                                (writes fast.*) │
                     ▼                                                                 ▼
            training set A ───────────► equivalence check (must be identical) ◄──── training set B
                     │                                                                 │
                     ▼                                                                 ▼
         AdmissionRateModel(seed=461)                                AdmissionRateModel(seed=461)
                     └──────────────► results/report.md: cost differs, metrics identical ◄──┘
```

## What the model predicts

- **Admission** = an encounter with `ENCOUNTERCLASS` of `inpatient` or `emergency`
  (3,764 in the dataset).
- **Row** = one patient at the start of one month, Jan 2017 to Sep 2026 (113,603 rows).
- **Label** = the patient is admitted within the next 30 days.
- **Admission rate** = the sum of predicted probabilities ÷ patients alive that month,
  expressed per 1,000 patients.
- **Features:**
  - age, gender, income
  - prior admissions (365 days), ED visits (90 days), all visits (365 days),
    days since the last admission
  - active conditions, active medications, latest BMI
  - month of year

## The query pairs

| File | Inefficient pattern | Efficient rewrite | LOC (ineff / eff) |
|---|---|---|---|
| `01_admissions` | `SELECT *`, `YEAR(START)`, admission rule in a scalar UDF | column list, date range, `IN` matching the filtered index | 7 / 8 |
| `02_snapshots` | cursor + nested `WHILE` loop, a commit per patient, `NVARCHAR(36)` ids | set-based month list + one join | 23 / 15 |
| `03_utilization` | 4 correlated subqueries, text id converted per probe, date and admission tests in scalar UDFs | one `CROSS APPLY` range seek + conditional aggregation | 27 / 30 |
| `04_clinical` | correlated subqueries, "active on date" test in a scalar UDF, text parsed per row | `CROSS APPLY` range seeks + BMI pre-reduced to one row per day | 21 / 36 |
| `05_labels` | insert all rows, then `UPDATE` with `COUNT(*) > 0` | one pass with `EXISTS` | 13 / 15 |
| `06_training_set` | comma joins, scalar UDF, needless `DISTINCT` | ANSI joins, inline expression | 22 / 24 |
| **Total** | | | **113 / 128** |

The scalar UDFs live in [sql/schema/04_functions.sql](sql/schema/04_functions.sql). Each
defaults its date to `GETDATE()`, a common legacy pattern that makes SQL Server unable to
inline it, so every call runs separately and keeps the query on a single thread.
`fn_is_admission` also runs a lookup query against `dbo.encounter_class_rules` on every call.

Measured on this setup (Docker, 4 CPUs, `--runs 5`): about 97 s per inefficient run vs.
about 3.3 s per efficient run (about 30x), and about 9 minutes for the whole benchmark.
The inefficient SQL is deliberately kept runnable: per-row commits in 02 took about 12
minutes per run, and wrapping the indexed `PATIENT` / `CODE` columns in functions in
03/04 scanned the whole table for every snapshot row (hours per run).
`00_create_db.sql` sets `MAXDOP = 4` to match the container's 4-CPU limit, which made
both variants 2-4x faster.

LOC = non-blank lines once comments are removed (`count_loc` in
[pipeline/sql_runner.py](pipeline/sql_runner.py)). The efficient SQL is **not shorter
overall**, so the speedup comes from what the optimizer can do with the query, not from
writing less code.

## Repository layout

```
docker-compose.yml           SQL Server 2022 container (dataset mounted at /data)
sql/schema/                  00 create DB → 01 stage + BULK INSERT → 02 typed tables → 03 indexes → 04 UDF
sql/queries/inefficient/     01..06: anti-pattern versions (write slow.*)
sql/queries/efficient/       01..06: efficient versions   (write fast.*)
pipeline/
  config.py                  paths, connection string, seed, train/test cutoff
  sql_runner.py              loads .sql files, splits on GO, measures CPU/reads/time, counts LOC
  features.py                runs a query folder in order → training-set DataFrame + metrics
  equivalence.py             proves both training sets are identical (and fingerprints them)
  model.py                   AdmissionRateModel: gradient boosting + monthly rate aggregation
  report.py                  comparison tables → results/report.md
  __main__.py                orchestration
results/                     report.md + the CSVs behind it (final 5-run benchmark)
docs/running-the-experiment.md   full setup and benchmarking guide
```

## Running it

See [docs/running-the-experiment.md](docs/running-the-experiment.md) for the full guide.

The Synthea CSVs are not in git (several exceed GitHub's 100 MB limit). Extract the
dataset into `Synthea_Healthcare_Dataset/` first. The pipeline loads `patients.csv`,
`encounters.csv`, `conditions.csv`, `medications.csv` and `observations.csv`.

Create a file named `.env` in the repo root containing one line,
`MSSQL_SA_PASSWORD=<strong password>` (8+ characters with upper case, lower case, a digit
and a symbol). `.env` is gitignored, so never commit it. Then:

```bash
docker compose up -d
pip install -r requirements.txt      # also needs "ODBC Driver 18 for SQL Server"
python -m pipeline --setup --runs 1  # first time only: create DB, load CSVs, one smoke-test pass
python -m pipeline --runs 5          # warm benchmark (how the final results were produced)
python -m pipeline --runs 5 --cold   # optional: clear caches before every query
```

## Output: `results/report.md`

1. **Query cost table:** one row per query file plus a TOTAL row.
   - Columns: LOC, median ms, CPU ms and logical reads for each variant, plus speedup.
2. **Model table:** AUROC, PR-AUC, Brier score and monthly-rate MAE for each variant,
   with an `identical` column. Every value in it must be `True`.
3. **Fingerprint:** a hash of the training set, the same for both variants.

## Final results

Docker, 4 CPUs, warm cache, `--runs 5`. Times are medians. Full numbers are in
[results/report.md](results/report.md).

### Query cost

| Query | Inefficient (ms) | Efficient (ms) | Speedup | CPU ms (ineff / eff) | Logical reads (ineff / eff) |
|---|---:|---:|---:|---:|---:|
| `01_admissions` | 318 | 32 | 10.1x | 297 / 9 | 107,644 / 834 |
| `02_snapshots` | 4,041 | 288 | 14.0x | 1,099 / 355 | 247,554 / 239,643 |
| `03_utilization` | 66,279 | 419 | 158.4x | 59,828 / 1,300 | 4,648,065 / 367,713 |
| `04_clinical` | 24,420 | 1,044 | 23.4x | 22,327 / 3,562 | 3,300,614 / 1,176,581 |
| `05_labels` | 222 | 191 | 1.2x | 361 / 205 | 16,460 / 111,352 |
| `06_training_set` | 2,109 | 1,314 | 1.6x | 1,946 / 1,383 | 21,434 / 9,401 |
| **Total** | **97,387** | **3,287** | **29.6x** | **85,858 / 6,814** | **8,341,771 / 1,905,524** |

### Model (identical for both variants)

| Metric | Value |
|---|---:|
| AUROC | 0.715 |
| PR-AUC | 0.149 |
| Brier score | 0.0136 |
| Monthly rate MAE (per 1,000 patients) | 3.6 |

Equivalence check: **PASS**. Both training sets have fingerprint `5f46cd9272c1b590`.

About 1.5% of rows are positive. PR-AUC is about 10x that base rate. Predicting 1.5% for
every row would give a Brier score of about 0.0148, so the model is calibrated but only
moderately predictive. That is enough here: its job is to show both training sets give
the same result.

### Limitations

- One machine and one dataset size (1,183 patients), warm cache only.
- All inefficient runs execute before all efficient runs, so drift during a session
  (tempdb or log growth) affects one side more than the other.
- Docker on Windows has slow log flushes, which inflates the cost of the per-patient
  commits in inefficient `02_snapshots`.