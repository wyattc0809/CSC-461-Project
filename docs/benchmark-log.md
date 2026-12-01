# Benchmark log: inefficient vs. efficient SQL

A record of every pipeline run made while getting the project working on the Docker SQL
Server container (30 Nov 2026), the final 5-run benchmark, and what the numbers show.

**Headline:** the efficient SQL produces an identical training set about **30x faster**
(3.3 s vs. 98 s per run). Most of the gap comes from scalar user-defined functions (UDFs)
that run once per row. A full 5-run benchmark, setup included, takes **8 min 39 s**.

---

## 1. Environment

| Item | Value |
|---|---|
| Host | Windows 11, Docker Desktop, 12 logical cores |
| Database | SQL Server 2022 CU16 (16.0.4165.4), Developer edition, Linux container |
| Container limits | 4 CPUs, 6 GB memory (`docker-compose.yml`) |
| Database settings | compatibility level 160, Query Store on, `MAXDOP = 4` |
| Client | Python venv, pyodbc 5.1, ODBC Driver 18, pandas 2.2, scikit-learn 1.5.1 |
| Cache mode | warm (no `--cold`): physical reads were 0 in every run |

### Data loaded (`--setup`)

| Table | Rows |
|---|---|
| clin.patients | 1,183 |
| clin.encounters | 77,490 |
| clin.conditions | 43,804 |
| clin.medications | 68,489 |
| clin.observations | 956,629 |

Training set: **113,603 rows**, one per (patient, month start), Jan 2017 to Sep 2026.
**1,718 positive labels (1.51%)**. The time split at 2024-01-01 gives 80,883 training rows
and 32,720 test rows.

---

## 2. Run history

Each attempt, what happened, and what was changed in response.

| # | Run | Result | Cause | Change made |
|---|---|---|---|---|
| A | `--setup --runs 5` | Failed while loading CSVs | `CODEPAGE = '65001'` isn't supported by SQL Server on Linux | Setup step uses `CODEPAGE = 'RAW'` when the server reports Linux (`pipeline/__main__.py`) |
| B | `--setup --runs 5` | Setup OK. Stopped by hand during inefficient run 1 | Cursor in `02_snapshots` inserted about 134 rows/s; each single-row INSERT committed on its own and waited on a log flush (`WRITELOG`, `PREEMPTIVE_OS_FLUSHFILEBUFFERS`). About 12 min per run, about 1-2 h for 5 runs | Cursor wrapped in one transaction |
| C | Per-query timing, 5-min cap | Inefficient 03 never finished | `CONVERT(NVARCHAR(36), e.PATIENT) = ...` blocked the index seek, so every one of 113K probes scanned all 77K encounters (about 35 billion row checks, estimated hours). 491 s of CPU in 42 s | Conversion moved to the snapshot side of the comparison (03, 04). `RTRIM(o.CODE) = N'..'` dropped (04) |
| D | Per-query timing | Inefficient 26 s, efficient 22 s per run | Efficient 03/04 were set-based but slow (see 4.5). 12 threads ran inside a 4-CPU quota | Efficient 03/04 rewritten. `MAXDOP = 4` added to setup |
| E | `--runs 1` | PASS. Inefficient about 8 s, efficient about 4.3 s | Gap too small (about 2x). Model monthly-rate error was 371 per 1,000 | Non-inlinable scalar UDFs added to the inefficient SQL. `class_weight="balanced"` removed from the model |
| F | Per-query timing | Inefficient 55 s per run | Below the 10-20 min target for a 5-run benchmark | `fn_is_admission` (lookup UDF) added to 01/03. 02 commits per patient |
| **G** | **`--setup --runs 5`** | **PASS. 8 min 39 s total** | See section 3 | Final version |

### Per-query wall time across versions (ms, one run)

| Query | B: original | D: after first fixes (MAXDOP 12) | E: MAXDOP 4 | G: final (median of 5) |
|---|---|---|---|---|
| ineff 01_admissions | 266 | 82 | 27 | 318 |
| ineff 02_snapshots | about 720,000 (est.) | 2,495 | 783 | 4,041 |
| ineff 03_utilization | did not finish (hours) | 6,246 | 1,314 | 66,279 |
| ineff 04_clinical | did not run | 8,979 | 1,495 | 24,420 |
| ineff 05_labels | did not run | 1,089 | 240 | 222 |
| ineff 06_training_set | did not run | 6,971 | 4,124 | 2,109 |
| eff 01_admissions | did not run | 118 | 28 | 32 |
| eff 02_snapshots | did not run | 1,547 | 329 | 288 |
| eff 03_utilization | did not run | 5,780 | 365 | 419 |
| eff 04_clinical | did not run | 10,486 | 823 | 1,044 |
| eff 05_labels | did not run | 624 | 178 | 191 |
| eff 06_training_set | did not run | 3,853 | 2,585 | 1,314 |

The inefficient times rise from E to G on purpose: G adds the per-row scalar UDFs.

---

## 3. Final benchmark (run G)

Command: `python -m pipeline --setup --runs 5`, started 02:56:21, finished 03:05:00.

| Phase | Start | End | Duration |
|---|---|---|---|
| Setup (create DB, load CSVs, indexes, functions) | 02:56:21 | 02:56:30 | 9 s |
| Inefficient SQL, 5 runs + model | 02:56:30 | 03:04:42 | 8 min 12 s |
| Efficient SQL, 5 runs + model | 03:04:42 | 03:04:59 | 17 s |
| Equivalence check + report | 03:04:59 | 03:05:00 | 1 s |
| **Total** | | | **8 min 39 s** |

### 3.1 Every run (wall ms / logical reads)

**Inefficient**

| Query | Run 1 | Run 2 | Run 3 | Run 4 | Run 5 |
|---|---|---|---|---|---|
| 01_admissions | 343 / 108,088 | 318 / 107,610 | 302 / 107,646 | 387 / 107,636 | 303 / 107,644 |
| 02_snapshots | 4,352 / 247,553 | 4,040 / 247,554 | 3,899 / 247,556 | 4,010 / 247,561 | 4,046 / 247,551 |
| 03_utilization | 63,737 / 4,649,228 | 67,442 / 4,647,971 | 66,279 / 4,648,069 | 72,085 / 4,648,051 | 65,119 / 4,648,065 |
| 04_clinical | 24,420 / 3,302,291 | 24,279 / 3,300,621 | 25,787 / 3,300,614 | 23,926 / 3,300,608 | 24,476 / 3,300,614 |
| 05_labels | 222 / 16,510 | 247 / 16,466 | 265 / 16,448 | 213 / 16,450 | 218 / 16,460 |
| 06_training_set | 2,204 | 2,031 | 2,697 | 2,017 | 2,109 |
| **Run total (s)** | **95.3** | **98.4** | **99.2** | **102.6** | **96.3** |

**Efficient**

| Query | Run 1 | Run 2 | Run 3 | Run 4 | Run 5 |
|---|---|---|---|---|---|
| 01_admissions | 36 / 901 | 30 / 829 | 32 / 831 | 29 / 834 | 46 / 837 |
| 02_snapshots | 288 / 239,643 | 318 / 240,146 | 275 / 239,611 | 288 / 239,691 | 327 / 239,421 |
| 03_utilization | 376 / 367,306 | 418 / 367,812 | 463 / 367,814 | 469 / 367,713 | 400 / 367,231 |
| 04_clinical | 1,044 / 1,180,725 | 1,072 / 1,176,032 | 1,009 / 1,176,581 | 1,047 / 1,176,468 | 972 / 1,176,581 |
| 05_labels | 193 / 111,328 | 191 / 111,354 | 195 / 111,934 | 186 / 111,200 | 184 / 111,352 |
| 06_training_set | 1,288 | 1,296 | 1,330 | 1,435 | 1,314 |
| **Run total (s)** | **3.2** | **3.3** | **3.3** | **3.5** | **3.2** |

06 returns 113,603 rows to Python. Its time includes the transfer, so its reads are left
out above.

### 3.2 Summary (median of 5 runs)

| Query | LOC ineff / eff | ms ineff | ms eff | Speedup | CPU ms ineff | CPU ms eff | Reads ineff | Reads eff |
|---|---|---|---|---|---|---|---|---|
| 01_admissions | 7 / 8 | 318 | 32 | 10.1x | 297 | 9 | 107,644 | 834 |
| 02_snapshots | 23 / 15 | 4,041 | 288 | 14.0x | 1,099 | 355 | 247,554 | 239,643 |
| 03_utilization | 27 / 30 | 66,279 | 419 | **158.4x** | 59,828 | 1,300 | 4,648,060 | 367,713 |
| 04_clinical | 21 / 36 | 24,420 | 1,044 | 23.4x | 22,327 | 3,562 | 3,300,610 | 1,176,580 |
| 05_labels | 13 / 15 | 222 | 191 | 1.2x | 361 | 205 | 16,460 | 111,352 |
| 06_training_set | 22 / 24 | 2,109 | 1,314 | 1.6x | 1,946 | 1,383 | 21,434 | 9,401 |
| **Total** | **113 / 128** | **97,387** | **3,287** | **29.6x** | **85,858** | **6,814** | **8,341,770** | **1,905,520** |

### 3.3 Run-to-run stability

| Query | Ineff min / max (ms) | Ineff CV | Eff min / max (ms) | Eff CV |
|---|---|---|---|---|
| 01_admissions | 302 / 387 | 10.8% | 29 / 46 | 19.9% |
| 02_snapshots | 3,899 / 4,352 | 4.1% | 275 / 327 | 7.4% |
| 03_utilization | 63,737 / 72,085 | 4.8% | 376 / 469 | 9.4% |
| 04_clinical | 23,926 / 25,787 | 2.9% | 972 / 1,072 | 3.8% |
| 05_labels | 213 / 265 | 9.6% | 184 / 195 | 2.3% |
| 06_training_set | 2,017 / 2,697 | 12.7% | 1,288 / 1,435 | 4.5% |
| **Run total** | **95.3 s / 102.6 s** | **2.9%** | **3.2 s / 3.5 s** | **2.7%** |

CV = coefficient of variation (standard deviation ÷ mean).

### 3.4 Scalar UDF calls (from `sys.dm_exec_function_stats`, 5 runs)

| Function | Used in | Calls (total) | Calls per run | Own CPU per call |
|---|---|---|---|---|
| `fn_days_between` | ineff 03 | 140,949,825 | 28.2 M | 0.82 µs |
| `fn_is_active` | ineff 04 | 45,237,235 | 9.0 M | 0.99 µs |
| `fn_is_admission` | ineff 01, 03 | 5,316,085 | 1.06 M | 4.89 µs |
| `fn_age_years` | ineff 06 | 568,015 | 113,603 | 1.45 µs |

### 3.5 Model results (identical for both variants)

| Metric | Value | Before the model fix (run E) |
|---|---|---|
| AUROC | 0.7153 | 0.7121 |
| PR-AUC | 0.1489 | 0.1377 |
| Brier score | 0.0136 | 0.1652 |
| Monthly rate MAE (per 1,000 patients) | **3.6** | 370.9 |

Equivalence check: **PASS**. Training-set fingerprint `5f46cd9272c1b590`. The fingerprint
was the same in runs E and G, so none of the query rewrites changed the data.

---

## 4. Insights

### 4.1 Per-row scalar functions cost the most

`03_utilization` has the largest gap (158x), and almost all of it comes from UDFs that
can't be inlined. Each call is tiny (`fn_days_between` uses 0.82 µs of its own CPU), but
the correlated subqueries call it **28 million times per run**. The functions also force a
single-threaded plan: the inefficient queries use about 0.9 ms of CPU per ms of wall time
(one core), while efficient 03/04 use 3.1-3.4 (spread across the 4 cores).

The function statistics also **under-report** the real cost. `fn_is_admission` reports
4.9 µs of its own CPU per call, about 5 s per run. Yet adding it to 03 took the query from
25 s to 66 s, about 40 µs per call. Most of the cost is the overhead of invoking the
function and running its lookup query, which isn't counted against the function. Measure
the query with and without the function rather than trusting the function stats.

### 4.2 A function on an indexed column can make a query unrunnable

The original inefficient 03 wrapped the indexed column: `CONVERT(NVARCHAR(36), e.PATIENT)
= s.patient_id`. That blocks the index seek, so each of the 113K probes scanned the whole
encounters table, about 35 billion row checks (estimated hours). Moving the conversion to
the other side, `e.PATIENT = CONVERT(UNIQUEIDENTIFIER, s.patient_id)`, does the same amount
of conversion work but keeps the seek. That one change moved 03 from "hours" to seconds.
Which side of the `=` a function sits on matters more than whether it's there at all.

### 4.3 Commit frequency dominates row-by-row inserts

`02_snapshots` inserted the same 113,603 rows under three commit strategies:

| Commit strategy | Commits | Time per run |
|---|---|---|
| Every INSERT commits on its own | 113,603 | about 12 min (about 134 rows/s) |
| One transaction per patient (final) | 1,183 | 4.0 s |
| One transaction for everything | 1 | 0.8-2.5 s |
| Set-based (efficient) | 1 | 0.29 s |

Final 02 uses 1.1 s of CPU in 4.0 s of wall time. The rest is waiting for the log to be
flushed to disk, which is slow on Docker for Windows. The cursor itself is a smaller cost
than committing too often.

### 4.4 Environment settings move both variants together

Docker limits the container to 4 CPUs, but SQL Server saw the host's 12 cores and split
each query 12 ways. Capping parallelism to match the quota (`MAXDOP = 4`) made everything
2-4x faster:

| Query | MAXDOP 12 (default) | MAXDOP 4 | MAXDOP 1 |
|---|---|---|---|
| eff 03_utilization | 2,864 ms | **792 ms** | 1,464 ms |
| eff 04_clinical | 10,696 ms | **3,406 ms** | 4,712 ms |
| ineff 03_utilization | 6,089 ms | **2,794 ms** | 6,289 ms |
| ineff 04_clinical | 8,844 ms | **3,408 ms** | 8,401 ms |

(Measured during run D, before the final query rewrites.) The setting applies to both
variants equally, but it changes absolute times a lot. Anyone reproducing these numbers
needs the same CPU limit and `MAXDOP` setting.

### 4.5 Set-based code still has to be checked against the plan

The original efficient 03 and 04 were set-based and still slow (5.8 s and 10.5 s):

- **03:** the optimizer chose a *many-to-many merge join* on patient. It paired every
  snapshot with every encounter of that patient (about 7M pairs through a temporary work
  table) and then discarded most of them: 26.6 s of CPU in one operator. Rewriting it as
  `CROSS APPLY` with `OPTION (LOOP JOIN)` lets each snapshot jump to its own 365-day window
  instead. 5.8 s → 0.42 s.
- **04:** `OUTER APPLY TOP 1 ... ORDER BY DATE DESC, VALUE_NUM DESC` ran 113,603 tiny
  sorts, because the index covers the date but not the value tie-break: 40 s of CPU.
  Reducing the BMI readings to one row per (patient, day) first removed the sorts.
  10.5 s → 1.0 s.

The fixes came from reading the actual execution plans, not from the shape of the SQL.

### 4.6 Logical reads don't predict time

- **05_labels:** the efficient version does **7x more** reads (111K vs. 16K) and is still
  slightly faster.
- **04_clinical:** the inefficient version does 2.8x more reads but takes **23x** longer,
  because its cost is CPU spent in function calls, not page reads.

Read counts suggest where to look. Wall time and CPU time are what count.

### 4.7 About 40% of an efficient run is the transfer to Python

`06_training_set` takes 1.3 s in the efficient run, but the SQL itself runs in about
0.4 s. The rest is pyodbc fetching 113,603 rows of 14 columns and pandas building the
DataFrame. Both variants return identical rows, so this cost is the same for both. Further
SQL tuning would barely move the efficient total; only a faster client transfer would.

### 4.8 Five warm runs are enough, at this scale

Per-run totals vary by under 3% (CV 2.9% inefficient, 2.7% efficient), and the slowest
inefficient run (102.6 s, caused by an outlier 72 s in 03 during run 4) is only 4% above
the median. Very short queries are noisier (efficient 01: 29-46 ms, CV 20%), so speedups
for them are less reliable than for 03/04. Physical reads were 0 throughout: everything
fit in memory, so this is a **warm-cache** comparison. A `--cold` run would add disk reads
and narrow the ratios.

### 4.9 Faster SQL isn't shorter SQL

The efficient set has **13% more lines** (128 vs. 113) and is 30x faster. Efficient 04 is
the longest file (36 lines vs. 21) and has a 23x speedup. The gains come from giving the
optimizer index-friendly predicates and avoiding per-row work, not from writing less code.

### 4.10 The model now produces usable rates, and is identical across variants

- **Bug:** `class_weight="balanced"` upweighted the 1.5% positive rows about 65x, which
  inflated every predicted probability. The predicted monthly rate was off by 371 per 1,000.
- **Fix:** removing the weighting brought the error down to **3.6 per 1,000**, and the
  Brier score fell from 0.165 to 0.014. AUROC was essentially unchanged (0.712 → 0.715),
  because weighting shifts probabilities but barely changes how rows rank.
- **Quality:** PR-AUC of 0.149 is about 10x the 1.5% base rate. It's a weak-to-moderate
  model, which is fine here: its job is to confirm both training sets give the same result.
- **Equivalence:** all four metrics match exactly between the variants, which together
  with the fingerprint shows the rewrites changed cost and nothing else.

---

## 5. Caveats

- **One machine, one dataset size** (1,183 patients). Ratios would change with scale: the
  correlated-subquery and UDF costs grow with rows × rows-per-patient.
- **Warm cache only.** Run `python -m pipeline --runs 5 --cold` to measure with an empty
  buffer pool.
- **Docker on Windows** has slow log flushes, which inflates the cost of frequent commits
  (4.3) compared with a native install or a Linux host.
- **Wall time includes client-side work** (statement round trips, and for 06 the row
  transfer). CPU time and reads come from the server's per-session counters.
- **Earlier runs (B-F) used different versions of the query files**, so only run G's
  numbers describe the current code.

## 6. Reproduce

```bash
docker compose up -d
python -m pipeline --setup --runs 5      # about 9 minutes; writes results/report.md
python -m pipeline --runs 5 --cold       # optional: cold-cache comparison
```
