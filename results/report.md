# Inefficient vs. efficient SQL: admissions pipeline

Training set: **113,603 rows**, identical for both variants (fingerprint `5f46cd9272c1b590`).

## Query cost (median of runs)

| query           |   LOC (ineff) |   LOC (eff) |   ms (ineff) |   ms (eff) |   CPU ms (ineff) |   CPU ms (eff) |    reads (ineff) |      reads (eff) | speedup   |   LOC delta |
|:----------------|--------------:|------------:|-------------:|-----------:|-----------------:|---------------:|-----------------:|-----------------:|:----------|------------:|
| 01_admissions   |             7 |           8 |        317.7 |       31.5 |              297 |              9 | 107644           |    834           | 10.1x     |           1 |
| 02_snapshots    |            23 |          15 |       4040.5 |      288.2 |             1099 |            355 | 247554           | 239643           | 14.0x     |          -8 |
| 03_utilization  |            27 |          30 |      66279.1 |      418.5 |            59828 |           1300 |      4.64806e+06 | 367713           | 158.4x    |           3 |
| 04_clinical     |            21 |          36 |      24419.6 |     1044.1 |            22327 |           3562 |      3.30061e+06 |      1.17658e+06 | 23.4x     |          15 |
| 05_labels       |            13 |          15 |        221.5 |      191.1 |              361 |            205 |  16460           | 111352           | 1.2x      |           2 |
| 06_training_set |            22 |          24 |       2109   |     1313.7 |             1946 |           1383 |  21434           |   9401           | 1.6x      |           2 |
| TOTAL           |           113 |         128 |      97387.4 |     3287.1 |            85858 |           6814 |      8.34177e+06 |      1.90552e+06 | 29.6x     |          15 |

## Model results (same features, same seed, so they should match exactly)

|                           |   inefficient |   efficient | identical   |
|:--------------------------|--------------:|------------:|:------------|
| auroc                     |      0.715339 |    0.715339 | True        |
| pr_auc                    |      0.148922 |    0.148922 | True        |
| brier                     |      0.013571 |    0.013571 | True        |
| monthly_rate_mae_per_1000 |      3.61412  |    3.61412  | True        |
