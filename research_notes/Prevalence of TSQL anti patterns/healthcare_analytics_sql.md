# How SQL Is Written in Healthcare / Clinical Analytics, and How Likely Common T-SQL Anti-Patterns Are There

Scope note: how likely the project's "inefficient" patterns are to appear in real healthcare analytics code. The patterns are SELECT *, non-SARGable functions in WHERE, GUIDs stored as NVARCHAR, cursor/WHILE snapshot building, per-row correlated subqueries, per-row scalar UDFs, insert-then-UPDATE labels, comma joins and unnecessary DISTINCT.
Evidence labels used below: **[MEASURED]** = counted or benchmarked data; **[DOC]** = official or vendor documentation, or published code; **[ANECDOTE]** = blog, forum or practitioner post; **[INFERENCE]** = my reasoning, not from a source.

---

## 1. Who writes clinical/analytics SQL, with what tools/data models, and what SQL training do they have?

### Takeaway
Most healthcare SQL is written by report writers, data analysts, informaticists and researchers working against vendor reporting databases (Epic Clarity/Caboodle on SQL Server or Oracle), research models (OMOP, MIMIC) and NHS SQL Server estates. Their training centres on the vendor data model, not on query tuning. No source quantifies their SQL-performance skill. The OHDSI and MIMIC communities, by contrast, publish curated set-based SQL.

### Cited Findings
- **Epic Clarity platform/size [DOC/institutional]:** Clarity is Epic's relational reporting database. A nightly ETL copies data into it from the Chronicles production database. Penn Medicine describes it as "over 18,000 tables" — [Penn Medicine DAC](https://www.med.upenn.edu/dac/epic-clarity-data-warehousing.html). An older UCSF colloquium slide (2017) lists 12,531 tables, updated nightly — [UCSF 2017 colloquium](https://data.ucsf.edu/sites/g/files/tkssra746/f/2017ColloquiumLudwigIdentifiedData.pdf). Table counts vary by version and site.
- Clarity runs on Microsoft SQL Server or Oracle. The ETL typically runs nightly, and Chronicles is kept off-limits for heavy analytical SQL so it does not slow clinical workflows — [Mindbowser, "Epic Clarity" (vendor blog, secondary)](https://www.mindbowser.com/understanding-epic-clarity/); [Nirmitee blog (secondary)](https://nirmitee.io/blog/epic-clarity-data-integration/).
- **Users of Clarity [secondary]:** Clarity is described as "used by biomedical informaticists, biostatisticians, and compliance analysts to write complex SQL extracts." One source claims a single encounter summary often needs 8–15 table joins — [CASRAI guide (aggregator; low confidence)](https://casrai.org/guides/epic-cogito).
- **Training/certification [institutional]:** At Duke, Clarity Data Model certification requires three foundational courses plus one clinical, access or revenue data-model course, with exams or projects. Training happens on site at Epic and can usually be finished within a month — [Duke Data Prospector](https://dataprospector.duke.edu/node/12). Vanderbilt gates Clarity access on certification or proficiency in Epic's Clinical Data Model — [VUMC Epic Data Resources](https://www.vumc.org/vclic/node/194). Epic certifications require employer sponsorship. One guide says Clarity certification involves SQL but Caboodle certification does not — [Folio3 Digital Health (vendor blog)](https://digitalhealth.folio3.com/blog/epic-clarity-database-reporting-certification-guide/).
- Job ads for Clarity report writers list "strong proficiency in SQL with experience in writing complex queries, performance tuning" — [Dice job posting](https://www.dice.com/job-detail/eed87a1b-5ecb-4488-a1a6-3e6d70f3f840). [ANECDOTE: one posting; it shows what employers ask for, not what staff can do.]
- **Caboodle vs Clarity [ANECDOTE, practitioner, 2026]:** Corewell Health's CHRI team (Roger Carlson, OHDSI Forums, 10 Apr 2026) ran parallel Clarity→OMOP and Caboodle→OMOP pipelines and recommends Caboodle. Reasons given: "Fact/Dim joins replace Clarity's heavily normalized tables." Builds ran "1.8x faster (7m vs 13m)," with 61.3M vs 51.5M clinical rows — [OHDSI Forums, "OMOP VI: The Undiscovered Caboodle"](https://forums.ohdsi.org/t/omop-vi-the-undiscovered-caboodle/25210).
- **OHDSI/OMOP [DOC]:** OHDSI SQL "is mainly a subset of the SQL Server SQL dialect." SqlRender translates it to other platforms so users "'speak' the same SQL language across all OHDSI databases" — [The Book of OHDSI, ch. 9](https://ohdsi.github.io/TheBookOfOhdsi/SqlAndR.html). Current SqlRender targets include SQL Server, Oracle, PostgreSQL, Redshift, Impala, Netezza, BigQuery, PDW, Snowflake, Synapse, Spark and SQLite — [SqlRender CRAN manual](https://cran.r-project.org/web/packages/SqlRender/refman/SqlRender.html).
- **NHS [DOC/MEASURED-weak]:** NHS Wales (Digital Health and Care Wales) publishes a formal T-SQL coding standard for its software developers. Its stated purpose includes "quoting examples of working practices that have contributed to clinical incidents" — [DHCW T-SQL Coding Standard, introduction](https://gigcymru.github.io/dhcw-software-engineering-handbook/t-sql-coding-standard/introduction). It names two incidents. In 2016, "a failure to run SQL code analysis checks and deploy from source control prevented referrals." In 2017, "a failure to deploy the correct stored procedure led to a delay in referring a patient with urgent suspected cancer." It also says "Prefer COALESCE to ISNULL" and "Prefer CAST to CONVERT," and that analysts should not "Expect your DBA to performance tune your queries" — [DHCW General good practice](https://gigcymru.github.io/dhcw-software-engineering-handbook/t-sql-coding-standard/general-good-practice). These incidents are deployment and process failures, not performance failures.
- An NHS England analytics review found that "awareness and use of these current competency frameworks is very low" among analysts. The AnalystX workforce survey (March 2022) reported "gaps in specific technical skills" — [NHS Transformation Directorate blog](https://transform.england.nhs.uk/blogs/giving-structure-and-support-to-uplift-the-analytical-workforce); [AnalystX survey key findings PDF (could not be fetched; snippet only)](https://www.nhsx.nhs.uk:443/documents/146/AnalystX_Observatory_State_of_the_Nation_Workforce_survey_key_findings_211022_REVIEWED.pdf).
- On one ITJobsWatch page of NHS-tagged UK job adverts, SQL Server was the third most common co-occurring skill (26 postings, 7.65%). No date range is given — [ITJobsWatch NHS](https://www.itjobswatch.co.uk/jobs/uk/nhs.do). [MEASURED but weak: job-ad counts.]
- **General SQL usage among developers [MEASURED, survey]:** In 2024, SQL was used by about 51% of Stack Overflow survey respondents, behind JavaScript (62%), HTML/CSS (53%) and roughly level with Python (51%) — [@IT summary of SO 2024](https://atmarkit.itmedia.co.jp/ait/articles/2407/29/news050.html). In 2023 SQL was fourth at about 49% — [DevOps.com](https://devops.com/key-insights-from-the-stack-overflow-2023-developer-survey/). A secondary summary says 2023 professional developers used SQL more than Python (52% vs 45%), while students used Python more (59% vs 37%). I could not verify this against the primary page — [SO 2023 survey](https://survey.stackoverflow.co/2023/). Data roles are a small share of SO respondents in 2024: data science/ML specialist 1.7%, Data/Biz 0.9%, DBA 0.3% — [SO 2024 developer profile](https://survey.stackoverflow.co/2024/developer-profile/).

### Inferences
- [INFERENCE] Healthcare SQL authors are mostly domain-trained analysts. Their certification covers the vendor's data model (which tables hold encounters, meds and problems), not execution plans or SARGability. This makes it plausible that patterns like SELECT *, functions on date columns and per-row lookups are common. No source measures this directly.
- [INFERENCE] Clarity is highly normalized, with thousands of tables and many joins per question. That pushes analysts toward views, reusable functions and per-row lookups to manage complexity. Epic's Caboodle star schema and published OMOP/MIMIC "concepts" are institutional responses to this complexity.
- [INFERENCE] SQL Server is the base dialect of the OHDSI community and a common Clarity platform. It is also widely used in NHS analytics, so a T-SQL-focused project is representative of a large slice of healthcare analytics.

### Gaps
- I found no survey that measures the SQL training or performance-tuning skill of Epic report writers, NHS analysts or clinical informaticists specifically.
- Epic's own Clarity documentation (UserWeb, Clarity Compass) is not public, so official Epic query-writing guidance could not be checked.
- I found no Oracle Health/Cerner (HealtheIntent/PowerInsight/CCL) sources. CCL is Cerner's own query language, which is a different setting.
- The AnalystX PDF could not be fetched (DNS failure), so its tool-usage percentages (SQL/R/Python/Excel) are unknown.
- I found no Stack Overflow breakdown of SQL usage by "data analyst" role in the published pages. It would need the raw dataset.

---

## 2. Is there evidence that EHR reporting databases (e.g., Epic Clarity) have performance problems from analyst-written queries (scalar functions, views, cursors in ETL)?

### Takeaway
There is indirect evidence: Clarity's normalized schema is widely described as slow for complex reporting, and organizations move to Caboodle or OMOP partly for this reason. But I found no public, measured source that blames Clarity slowness on specific analyst anti-patterns such as scalar UDFs or cursors. The link is inference based on general SQL Server behaviour.

### Cited Findings
- [ANECDOTE/vendor blog] Complex Clarity queries "can be slow and hard to maintain." Suggested fixes are reusable views and rebuilding reports in Caboodle — [Tactionsoft blog](https://www.tactionsoft.com/blog/epic-clarity-caboodle-reporting/). Clarity is described as slower than Caboodle's dimensional star schema for complex joins — [Mindbowser, Epic Caboodle](https://www.mindbowser.com/understanding-epic-caboodle/).
- [ANECDOTE, practitioner 2026] The Corewell team's Caboodle-based OMOP build ran 1.8x faster than the Clarity-based one (7 vs 13 min) — [OHDSI Forums](https://forums.ohdsi.org/t/omop-vi-the-undiscovered-caboodle/25210).
- [VENDOR BENCHMARK, older] An Oracle/Enkitec deck reports an average 91x improvement for one Epic Clarity reporting workload on Exadata. This is hardware/vendor marketing, not query rewriting — [Slideshare, "Epic Clarity running on Exadata"](https://www.slideshare.net/Enkitec/epic-clarity-running-on-exadata).
- [ANECDOTE] A community-generated Clarity script pattern uses Epic's `Clarity.dbo.fn_Get_Date_Params` function to set report dates and joins views such as `PAT_ENC_VIEW` and `CLARITY_DEP_VIEW`. This suggests function- and view-heavy query styles are normal in Clarity reporting. The source is an AI-code site and unverified — [codepal.ai](https://codepal.ai/chat/query/33VQPdVE/sql-query-optimization-techniques-guide). Low confidence.
- [DOC, general SQL Server] Scalar UDFs can stop SQL Server from parallelizing a query and hide their cost in the execution plan — [Brent Ozar, "How Scalar User-Defined Functions Slow Down Queries"](https://www.brentozar.com/?p=338254). A cursor inside a scalar UDF is a compounding pitfall, though "not every scalar UDF has to have a cursor in it in order for it to be horrible" — [Erik Darling](https://erikdarling.com/cursors-in-scalar-udfs-and-other-performance-pitfalls-in-sql-server/).
- [DOC, analogous reporting-tool vendor] Oracle BI Publisher guidance warns that PL/SQL "function calls in the WHERE clause of the query can result in multiple executions." It recommends filtering in WHERE and avoiding unneeded columns — [Oracle BIP Best Practices for SQL Data Sets](https://docs.oracle.com/middleware/12213/bip/BIPDM/GUID-478A2B1D-BC89-421E-9702-5749BA49EFD2.htm). This is not healthcare-specific, but Clarity on Oracle is a common deployment.
- [DOC] The OHDSI book's main performance advice is that "Temp tables ... when used correctly can dramatically improve performance of queries." It also warns that pulling millions of rows into R "is therefore not very efficient" — [Book of OHDSI ch. 9](https://ohdsi.github.io/TheBookOfOhdsi/SqlAndR.html).
- [MEASURED, OHDSI 2025 poster] DarwinBenchmark measures cohort execution and analytics-package runtimes across OMOP databases to "identify runtime and efficiency issues proactively." This is evidence that query runtime is an operational concern in OMOP networks — [OHDSI 2025 symposium poster](https://www.ohdsi.org/wp-content/uploads/2025/10/511-Nika-Ioanna_DarwinBenchmark_2025symposium-Ioanna-Nika.pdf).

### Inferences
- [INFERENCE] The existence of Caboodle, OMOP conversions and nightly-refreshed Clarity is consistent with analytical queries on normalized EHR schemas being expensive. The fix is usually re-modelling (star schema, pre-computed concepts), not training analysts to avoid anti-patterns.
- [INFERENCE] Scalar UDFs in Clarity reporting are plausible: Epic ships helper functions like `fn_Get_Date_Params`, and analysts write "age at encounter" and "is active" helpers. Their performance cost on SQL Server is well documented. The project's scalar-UDF anti-pattern is realistic, but I have no prevalence numbers.

### Gaps
- I found no public Epic guidance (UserWeb is login-only) on Clarity query performance, scalar function use or cursor use.
- I found no published study (JAMIA, JMIR, AMIA) that profiles analyst-written queries against a clinical data warehouse and attributes slowness to specific anti-patterns.
- I found no evidence on cursor usage inside Epic's own Clarity ETL.

---

## 3. How are common healthcare-analytics computations (as-of features, patient-month panels, 30-day readmission labels) written in practice: correlated subqueries, loops, window functions or set-based joins?

### Takeaway
Curated community code (MIMIC-code, OHDSI) is set-based: CTEs, window functions (ROW_NUMBER, LEAD), joins and temp tables. Practitioner and forum code shows a real legacy of cursors and per-row lookups, especially for readmission logic. For "latest value before date", forum answers show a mix of correlated subqueries, OUTER APPLY TOP 1 and window functions.

### Cited Findings
- **MIMIC-IV concept (set-based) [DOC/code]:** `weight_durations.sql` ("extracts weights for adult ICU patients with start/stop times") uses chained CTEs, `ROW_NUMBER()` with `PARTITION BY stay_id, weight_type ORDER BY charttime`, and `LEAD(starttime) OVER (PARTITION BY stay_id ORDER BY starttime)` to build validity intervals. It joins to `icustays` and uses no cursors or correlated subqueries — [MIT-LCP/mimic-code weight_durations.sql](https://raw.githubusercontent.com/MIT-LCP/mimic-code/main/mimic-iv/concepts/demographics/weight_durations.sql). This is the "as-of" interval pattern (an alternative to "latest BMI before date" correlated subqueries).
- **OHDSI examples [DOC]:** The Book of OHDSI computes age as `YEAR(observation_period_start_date) - year_of_birth` in a derived table joined on `person_id`. It finds first exposure with `ROW_NUMBER()`, applies prior observation as a join plus `DATEDIFF(...) >= 365`, and builds incidence rates with CTEs and LEFT JOINs to aggregated subqueries — all set-based — [Book of OHDSI ch. 9](https://ohdsi.github.io/TheBookOfOhdsi/SqlAndR.html). Note: OHDSI examples themselves apply functions (YEAR, DATEDIFF) to columns, though mostly in SELECT or join conditions.
- **30-day readmission, cursor legacy [ANECDOTE, 2019]:** Wenlei Cao was asked to rewrite a readmission-flag script built on a nested cursor that "works on one patient at a time (sorted by discharge date)." He notes that "Readmission rate calculation is a very common one in Healthcare field." The cursor "does not take full advantage of database engine power" and "could hit performance issue if not design properly." The rewrite uses ROW_NUMBER, LAG, DATEDIFF, a running SUM for segments and FIRST_VALUE. It still keeps a WHILE loop that repeats the UPDATE until values stabilize, because the chained 30-day-window rule is recursive. No timings are given — [wenleicao.github.io (1 Sep 2019)](https://wenleicao.github.io/Solve_Readmission_Issue_with_Windows_Analytic_Function).
- **Readmission via LAG/LEAD [DOC/tutorial]:** An MSSQLTips tip uses LAG/LEAD to compute days between a discharge and the next admission on claims data — [MSSQLTips tip 3468](https://www.mssqltips.com/sqlservertip/3468/sql-servers-lag-and-lead-functions-to-help-identify-date-differences/). A SQLServerCentral forum thread uses a self-join to the previous record with DATEDIFF — [SQLServerCentral](https://www.sqlservercentral.com/?p=318478). SAS community threads show the same task in SAS data steps (common among epidemiologists) — [SAS Communities](https://communities.sas.com/t5/SAS-Programming/Code-Not-Picking-Next-Visit-as-Readmit/m-p/557111).
- **"Latest lab before date" [ANECDOTE, forum]:** On SQLServerCentral, the closest-prior-lab-per-patient question is answered with `OUTER APPLY (SELECT TOP 1 ... WHERE patient = ... AND date < ref ORDER BY date DESC)`. Answerers recommend an index on (patient, date) and also suggest a ROW_NUMBER variant — [SQLServerCentral thread](https://www.sqlservercentral.com/?p=3939125). OUTER APPLY is semantically a correlated subquery that can return more than one row — [SQLServerCentral](https://www.sqlservercentral.com/?p=1733278).
- [DOC] Red Gate (Kathi Kellenberger) argues window functions "consistently outperform" their pre-window equivalents, correlated subqueries, for running aggregates and offset functions — [Simple Talk, Window Functions Part 3](https://www.red-gate.com/simple-talk/databases/sql-server/window-functions-in-sql-server-part-3-questions-of-performance/). Vertica docs note LEAD avoids "a more costly self-join" — [Vertica LEAD](https://www.vertica.com/docs/9.3.x/HTML/Content/Authoring/SQLReferenceManual/Functions/Analytic/LEADAnalytic.htm).

### Inferences
- [INFERENCE] The project's inefficient version (cursor-built monthly snapshots plus correlated subqueries per feature) matches the legacy and forum style seen in practice. The efficient version (window functions, interval joins, APPLY with supporting indexes) matches what curated research code (MIMIC, OHDSI) does. Both ends exist in the wild.
- [INFERENCE] Readmission labelling is a documented case where row-by-row logic persists. Chained-window rules ("a readmission resets the index stay") are hard to express in one set-based pass. A WHILE loop, recursive CTE or "quirky update" often remains even in rewrites, so a loop here is especially realistic.
- [INFERENCE] Correlated subqueries for "latest value before date" are not always slow. SQL Server can turn them into joins or apply operators, and with a (patient, date) index the TOP 1 seek is efficient. The project should show plan-level evidence, not assume it.

### Gaps
- I found no published patient-month panel or snapshot SQL (cursor or set-based) from a health system, and no Synthea-specific SQL Server analyses. Kaggle Synthea notebooks are mostly pandas.
- I did not verify whether mimic-code uses any correlated subqueries elsewhere. Only one concept file was inspected.
- I found no measured study of how often each style (cursor, correlated subquery, window) appears in healthcare SQL codebases.

---

## 4. Studies of SQL written by data analysts and scientists (non-developers): what anti-patterns and query features are typical?

### Takeaway
Two measured sources are relevant. SQLShare (SIGMOD 2016) found that hand-written queries by scientists with little database experience are diverse, view-chained and sometimes very complex, and that wildcard SELECT * is a default starting point. SQLCheck (SIGMOD 2020) found SELECT * and implicit columns among the most frequent anti-patterns in about 174K SQL statements from 1,406 GitHub apps, and measured an average 4x runtime impact for anti-patterns. Neither is healthcare-specific, and neither measures non-SARGable predicates, correlated subqueries or cursors.

### Cited Findings
- **SQLShare [MEASURED, SIGMOD 2016, Most Reproducible Paper Award]:** Jain, Moritz, Halperin, Howe and Lazowska ran SQL-as-a-service (on Azure SQL / SQL Server) for "scientists with minimal database experience." The workload is 24,275 hand-written queries over 3,891 user-uploaded tables in the life, physical and social sciences — [CMU DIG summary](https://dig.cmu.edu/publications/2016-sqlshare.html); [paper PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf). Details from the full text (same PDF):
  - Every uploaded table gets a wrapper view `SELECT * FROM T`, designed as "an initial example query for novice SQL users to operate from." SELECT * was institutionalised as the starting point.
  - About 56% of datasets were derived views, and multi-layer view hierarchies were common among the top 100 users. Users copied and pasted view definitions as templates. About 220 derived datasets used CASE for NULL injection, and about 200 used CAST to retype columns (in-SQL cleaning).
  - Feature use: sorting 24% of queries, outer joins 11%, top-k 2%, window functions (OVER) about 4%.
  - A noted "common but tedious pattern was to rename a single column, and then be forced to explicitly list out every other column." The authors ask for richer column wildcards, which explains why SELECT * is attractive to analysts.
  - Of about 25K queries from 2011–2015, 96% (24,096) were unique. 45.35% were column-distinct, against 0.2% of SDSS's 200K string-distinct queries. SDSS had only 686 unique query-plan templates. Among the top 10% most operator-diverse queries, SQLShare queries had about double the distinct operators of SDSS. Hand-written analyst queries are far more varied than GUI/app-generated logs.
- **SDSS SkyServer contrast [MEASURED, via SQLShare paper]:** The 7M-query SDSS log collapses to about 200K (3%) after string de-duplication, because many queries are app-generated (Google Earth plugin, SkyServer query composer) or copied sample queries — [SQLShare PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf).
- **SQLCheck [MEASURED, SIGMOD 2020]:** Dintyala, Narechania and Arulraj analysed 1,406 open-source GitHub database applications (about 174K embedded SQL statements), 15 Django apps, 31 Kaggle databases and a 23-student user study — [arXiv 2004.10232 / ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232); [NSF PAR copy](https://par.nsf.gov/servlets/purl/10147833). Table 3 (sqlcheck detector):
  - Column Wildcard Usage (SELECT *): 12,313 in GitHub apps; 54 in the user study.
  - Implicit Columns: 26,488 GitHub; 24 user study.
  - Generic Primary Key: 5,123 GitHub; 25 Kaggle DBs.
  - No Primary Key: 6,875 GitHub; 68 Kaggle.
  - Index Underuse: 506 GitHub.
  - DISTINCT and JOIN: only 4 GitHub. Too Many Joins: 4.
  - Kaggle databases also showed "Incorrect Data Type" (28) and "Missing Timezone" (12).
  - Total 63,058 anti-patterns in GitHub apps.
  - Performance: average runtime impact of 4x, maximum over 10,000x (PostgreSQL 11, 10M records). Examples: Multi-Valued Attribute removal gave 193–636x speedups; adding a missing FK index sped an UPDATE by 142x.
  - User study: 23 CS students wrote 987 statements, with a mean of 9.35 detected anti-patterns per participant.
- [MEASURED, survey] JetBrains' 2023 Developer Ecosystem data-science section reports SQL database use rising about 10 percentage points year over year among data-science respondents — [JetBrains DevEco 2023 Data Science](https://jetbrains.com/lp/devecosystem-2023/data-science).

### Inferences
- [INFERENCE] SQLCheck's very low "DISTINCT and JOIN" count (4) reflects what its detector catches, not true rarity. Unnecessary DISTINCT used to hide join fan-out is a commonly reported analyst habit, but I found no measured prevalence. The project should present it as plausible, not proven.
- [INFERENCE] SELECT * is the best-supported anti-pattern. It is the most frequent query-level anti-pattern in SQLCheck, the default template in SQLShare, and SQLShare users explicitly found column listing tedious.
- [INFERENCE] SQLShare's finding that analysts write long view chains and clean data in SQL with CASE and CAST suggests non-SARGable expressions (CAST/CONVERT/ISNULL on columns) are common in analyst SQL. The paper counts them as idioms, not as a performance problem.
- [INFERENCE] Weak typing is common in analyst-loaded data: SQLShare infers types from a prefix and falls back to strings, and Kaggle DBs show "Incorrect Data Type." This supports GUIDs or dates stored as NVARCHAR being realistic. Synthea's CSV export (UUID ids) loaded via a flat-file import wizard would also default to string types.

### Gaps
- I found no study that measures functions-on-columns (non-SARGable predicates), correlated subqueries, scalar UDFs or cursors in analyst-written SQL. SQLCheck's catalogue does not report them.
- I found no healthcare-specific query-log study comparable to SQLShare or SDSS.
- The Stack Overflow survey does not publish SQL use by data-analyst role in its summary pages.

---

## 5. Prevalence of row-by-row ETL (cursors, SSIS OLE DB Command, RBAR) in healthcare data warehousing

### Takeaway
I found no measured prevalence data. Only anecdotal evidence exists, such as legacy cursor-based readmission scripts being rewritten. The modern healthcare ETL examples found (OHDSI ETL, MIMIC concepts, Caboodle→OMOP) are set-based. Row-by-row ETL in healthcare is plausible legacy practice but unquantified.

### Cited Findings
- [ANECDOTE] Legacy nested-cursor readmission logic was found in a working environment and rewritten with window functions — [wenleicao.github.io, 2019](https://wenleicao.github.io/Solve_Readmission_Issue_with_Windows_Analytic_Function).
- [DOC] The OHDSI book recommends set-based processing with temp tables in the database, and warns against pulling millions of rows into R for processing — [Book of OHDSI ch. 9](https://ohdsi.github.io/TheBookOfOhdsi/SqlAndR.html).
- [ANECDOTE, 2026] The Corewell Clarity→OMOP and Caboodle→OMOP pipelines build all 16 OMOP domains in 7–13 minutes, implying set-based bulk processing — [OHDSI Forums](https://forums.ohdsi.org/t/omop-vi-the-undiscovered-caboodle/25210).
- [DOC] DHCW (NHS Wales) requires SQL code analysis and source-controlled deployment after clinical incidents tied to process failures. It does not quantify cursor use — [DHCW General good practice](https://gigcymru.github.io/dhcw-software-engineering-handbook/t-sql-coding-standard/general-good-practice).

### Inferences
- [INFERENCE] Cursors and WHILE loops are most likely in legacy stored procedures and in logic with sequential dependencies: readmission chains, episode grouping, monthly snapshot generation. Curated research pipelines avoid them.

### Gaps
- I found no surveys, papers or vendor data on how often healthcare ETL uses cursors or SSIS OLE DB Command row-by-row transforms.
- I could not see the DHCW subpages likely to cover cursors, SELECT *, datatypes and joins ("Table rules, columns and datatypes", "Working with database objects", "Essential good practice checklists"). Only the introduction and general-practice pages were read. Those subpages are a good next source.

---

### Overall likelihood summary per project anti-pattern (synthesised; see labels)
| Anti-pattern | Evidence strength for occurring in healthcare/analytics SQL |
|---|---|
| SELECT * | Strong (measured in general and analyst SQL: SQLCheck, SQLShare) |
| Functions on columns in WHERE (YEAR/DATEDIFF/CONVERT/ISNULL) | Moderate-indirect (analysts clean and cast in SQL per SQLShare; OHDSI examples use YEAR/DATEDIFF on columns; vendor warnings exist); no prevalence count |
| GUID ids as NVARCHAR / weak types | Moderate-indirect (SQLShare type inference falls back to strings; SQLCheck "Incorrect Data Type" in Kaggle DBs) |
| Cursor/WHILE snapshot or label building | Anecdotal (legacy readmission cursor scripts); unquantified |
| Correlated subqueries for as-of features | Anecdotal/forum (common "latest value before date" answers); curated code prefers window functions or intervals |
| Scalar UDFs per row | Plausible (Epic ships helper functions; SQL Server cost well documented); no healthcare prevalence data |
| Insert-then-UPDATE labels | Anecdotal (the readmission rewrite itself uses iterative UPDATEs) |
| Comma joins | No healthcare-specific evidence found |
| Unnecessary DISTINCT | Plausible; SQLCheck detected very few (4), likely a detector limitation; no measured analyst prevalence |
