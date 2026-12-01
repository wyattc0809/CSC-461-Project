# Per-Row Function Calls, Not Style Smells, Drive Real Cost

Most of the anti-patterns in the project's inefficient pipeline are realistic, and several are known to be common in production SQL Server code. How good the evidence is varies a lot from pattern to pattern. Only three patterns have measured prevalence:

- **SELECT \*** is the most frequent query smell in every code-mining study.
- **Non-SARGable predicates** were flagged on **roughly a third of more than 3,000 monitored SQL Servers**.
- **Plan-affecting implicit conversions** were flagged on **about 13%** of those servers.

Microsoft's own telemetry shows that procedural code is everywhere. Azure SQL Database holds **627 million UDFs**, and **about 11% of stored procedures** in real customer workloads contain a cursor or WHILE loop. For correlated subqueries, ISNULL wrappers, COUNT vs EXISTS, comma joins and redundant DISTINCT, the evidence is expert opinion, linter rule lists, analogues from other platforms, or inference.

SQL Server 2019/2022 removes the cost only of the cheap-to-detect style smells: COUNT(\*) > 0, comma inner joins, and DISTINCT on keys it can prove are unique. It does nothing for cursors, per-row commits, functions wrapped around indexed columns, or conversions applied to the indexed side of a comparison. Scalar UDF inlining helps only functions that avoid a long and growing list of constructs. One of those constructs is GETDATE(), and all four of the project's UDFs reference it.

The project's measurements fit this picture. 03_utilization is **158x** slower, almost entirely because of **28.2 million non-inlinable UDF calls per run**. Queries 05 and 06, whose distinguishing patterns are mostly ones the optimizer removes, finish within **1.2x and 1.6x** of their efficient versions. No study counts anti-patterns in Epic Clarity or NHS code. Even so, the people writing healthcare SQL (analysts certified on the data model, working against schemas with thousands of tables) and the data itself (UUID-keyed CSV extracts) make the project's patterns plausible. What the project exaggerates is density: nearly every pattern is stacked into nearly every query.

## Three patterns have counts; the rest rely on opinion and analogy

The measured evidence comes from two places: code-mining studies of open-source applications, and Microsoft or vendor telemetry from real servers. Neither covers closed-source healthcare T-SQL directly.

The largest code-mining study, SQLCheck (SIGMOD 2020), scanned about **174,000 SQL statements from 1,406 GitHub repositories**. It found **12,313 SELECT \* detections and 26,488 "implicit columns" detections**, together well over half of all 63,058 anti-patterns found. Its measured average runtime impact was 4x ([SQLCheck](https://ar5iv.labs.arxiv.org/html/2004.10232)). Muse et al. studied 150 Java projects and found SELECT \* in a **median 1.67% of queries per project (2.98% in business applications)**. In **80.5% of the files that had it, the smell was never removed** ([Muse et al., MSR 2020](https://ar5iv.arxiv.org/html/2201.02215)).

Server telemetry is the only population data for the predicate patterns. In Brent Ozar's July 2020 SQL ConstantCare snapshot of "over 3,000" servers:

- "Queries may have non-SARGable predicates" fired on **1,057–1,076 servers**.
- "Query Slowed by Implicit Conversion" fired on **387 servers**.
- "Query Forced to Run Single-Threaded" fired on **803 servers**, and the post's commentary links that warning to scalar functions.

Source: [Brent Ozar](https://www.brentozar.com/archive/2020/07/what-sql-constantcare-has-been-finding-in-your-servers-lately/). These are self-selected paying customers, and the checks look only at expensive cached plans, so the ratios are rough bounds rather than random-sample estimates.

Every other pattern relies on weaker evidence. That evidence comes from consultants' accounts of client work, from vendors deciding a pattern deserves a linter rule, or from analogues such as Rails `any?` vs `exists?`. No academic study scans T-SQL stored-procedure code for cursors, scalar UDFs, comma joins or functions wrapped around columns. That gap matters, because ORM-era web apps produce little of the hand-written procedural SQL typical of healthcare reporting. Missing evidence for those patterns does not mean they are rare.

Healthcare raises the odds rather than lowering them, though this rests on inference, not counts.

- **Large, normalized schemas.** Epic Clarity, a common SQL Server reporting target, has **over 18,000 tables** ([Penn Medicine](https://www.med.upenn.edu/dac/epic-clarity-data-warehousing.html)).
- **Training on the data model, not on tuning.** Clarity certification covers Epic's data models ([Duke](https://dataprospector.duke.edu/node/12)), not execution plans.
- **Low skills awareness.** An NHS England review found analysts' "awareness and use of these current competency frameworks is very low" ([NHS Transformation Directorate](https://transform.england.nhs.uk/blogs/giving-structure-and-support-to-uplift-the-analytical-workforce)).
- **Exception: curated research code is set-based.** MIMIC concepts use window functions and CTEs ([mimic-code](https://raw.githubusercontent.com/MIT-LCP/mimic-code/main/mimic-iv/concepts/demographics/weight_durations.sql)). Even so, the Book of OHDSI's own examples apply YEAR() and DATEDIFF() to columns ([Book of OHDSI](https://ohdsi.github.io/TheBookOfOhdsi/SqlAndR.html)).

| # | Pattern | Likelihood in real code | Strongest evidence type | Does SQL Server 2019/2022 remove the cost? | Project's use |
|---|---|---|---|---|---|
| 1 | SELECT \* / SELECT \* INTO | Very high | Measured (SQLCheck, Muse, SQLShare) | No for wide reads; SELECT INTO itself is harmless | Realistic |
| 2 | Non-SARGable predicates | High | Measured (ConstantCare, about one-third of servers) | No, except CAST(datetime AS date), which keeps a seek but reads a wider range | Realistic |
| 3 | GUIDs stored as NVARCHAR(36) | Moderate | Measured (387 servers) plus analogues | Partly: depends on which side is converted, and on collation | Realistic storage choice; conversion placement toned down |
| 4 | Cursor/WHILE, per-row INSERT, commit per patient | Moderate (about 11% of procedures have loops) | Measured (Microsoft workloads); commit frequency unmeasured | No automatic rewrite exists | Realistic shape; commit policy softened |
| 5 | Several correlated subqueries; TOP 1 vs MAX | Moderate–high | Expert opinion / forum practice | Often decorrelated (inference); TOP 1 with an index is cheap | Count of four per row is stacked |
| 6 | Non-inlinable scalar UDFs per row | High | Measured (Froid, Azure counts) | Only for eligible UDFs; GETDATE() blocks inlining | Realistic, densely applied |
| 7 | ISNULL(col, sentinel) in predicates | High (opinion) | Expert opinion | No, except on NOT NULL columns | Present only inside fn_is_active, not as a query predicate |
| 8 | Insert-all-then-UPDATE; COUNT(\*) > 0 | Moderate | Analogue (Rails `any?`) plus linters | COUNT > 0 rewritten to EXISTS since 2005; second pass not removed | Realistic, cheap at a 1.5% positive rate |
| 9 | Comma joins | Moderate in legacy code, low in new code | Linter rules only | Yes, for inner joins (identical plans) | Realistic, no expected cost |
| 10 | Unnecessary DISTINCT | Moderate (high among novices) | Student studies plus narrow detectors | Only when uniqueness is provable | Realistic; probably *not* removed here (heaps) |

## Index-defeating predicates are common, and the optimizer still pays for them

Non-SARGable predicates are the most common pattern in the list that carries real cost. Beyond the ConstantCare count, the experts write about them constantly. Brent Ozar lists "Wrapping columns in functions: ISNULL, COALESCE, LEFT, RIGHT, YEAR, etc." as the classic way to lose a seek ([Ozar](https://www.brentozar.com/?p=110468)). Bug-tracker studies of web applications find **missing or unused indexes to be the most common root cause of database performance bugs** (24 of 140 and 30 of 204) ([Shao et al., ICSME 2020](https://par.nsf.gov/servlets/purl/10277614)). Those studies do not count function-wrapped columns separately.

Modern SQL Server does not fix YEAR(START) >= 2016, a DATEDIFF on a column, or DATEADD on a column. The one partial exception is CAST(datetime AS date): it can still seek through a dynamic-seek range, but it reads a wider range and produces worse row estimates ([Brent Ozar](https://www.brentozar.com/?p=277026); [SQLServerCentral](https://www.sqlservercentral.com/forums/topic/converting-a-date-2/page/2)).

ISNULL(col, sentinel) has no prevalence count. Erik Darling nonetheless calls sloppy NULL handling "**one of the most common problems I see**". He also says the optimizer is still not "smart enough to figure out simple use of ISNULL", with a narrow exception for NOT NULL columns ([Darling](https://erikdarling.com/things-sql-server-vnext-should-address-isnull-sargability/); [riddle](https://erikdarling.com/a-sargability-riddle/)).

Tooling pushes in both directions:

- Microsoft's own SSDT rule SR0007 *recommends* wrapping nullable columns in ISNULL, which contradicts the SARGability advice ([Microsoft Learn](https://learn.microsoft.com/en-us/sql/tools/sql-database-projects/concepts/sql-code-analysis/sql-code-analysis)).
- NHS Wales's coding standard says "Prefer COALESCE to ISNULL" ([DHCW](https://gigcymru.github.io/dhcw-software-engineering-handbook/t-sql-coding-standard/general-good-practice)). COALESCE wrapped around a column is equally non-SARGable.

Following official guidance can therefore produce this pattern. In the project's final files, pattern 7 does not appear as a query predicate. It survives only as `@stop IS NULL OR …` inside fn_is_active, and only efficient/04's header mentions it. If the report claims to demonstrate ISNULL in a predicate, the code does not currently show it.

Implicit conversion from mixed ID types is real but conditional. Jonathan Kehayias called implicit conversions "**a growing trend**" in his tuning work. He showed that a VARCHAR column compared with an NVARCHAR value scans under the default US SQL collation but still seeks under a Windows collation ([Kehayias](https://www.sqlskills.com/blogs/jonathan/implicit-conversions-that-cause-index-scans/)). Solomon Rutzky traces the damage to the change in sort order, not to the conversion itself ([Rutzky](https://sqlquantumleap.com/2017/07/10/impact-on-indexes-when-mixing-varchar-and-nvarchar-types/)). Paul White shows that SQL Server often salvages a seek through hidden dynamic-seek operators, though "the plan might be way off overall" ([White](https://www.sql.kiwi/2012/01/dynamic-seeks-and-hidden-implicit-conversions.html)).

Real cases exist. A Joomla! performance bug came from joining a varchar id to an integer column, and was fixed by changing the column type ([Shao et al.](https://par.nsf.gov/servlets/purl/10277614)). Analyst-loaded data tends to fall back to string types ([SQLShare](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)), which makes NVARCHAR(36) GUIDs from Synthea-style CSV imports realistic.

Under Microsoft's [data type precedence](https://learn.microsoft.com/en-us/sql/t-sql/data-types/data-type-precedence-transact-sql) rules, uniqueidentifier ranks above nvarchar. An *implicit* comparison would therefore convert the NVARCHAR side and keep a seek on a UNIQUEIDENTIFIER index. (The research notes flagged this as unverified; this report's reading is that it holds.) The real damage comes from an explicit `CONVERT(NVARCHAR(36), indexed_guid_col)`. The project measured exactly this in run C: wrapping e.PATIENT made each of 113,000 probes scan 77,000 encounters, about **35 billion row checks, estimated at hours**. Moving the conversion to the other side brought the query back to seconds.

## Scalar UDF inlining rescues fewer functions than advertised

Scalar UDFs are the best-documented high-cost pattern, and Microsoft did the counting itself:

- **Tens of millions of T-SQL UDFs** in Azure SQL Database, with "**billions of daily invocations**" ([Froid, PVLDB 2017](https://ar5iv.labs.arxiv.org/html/1712.00498)).
- **627 million UDFs** in Azure SQL Database by 2021 ([Gupta & Ramachandra, PVLDB 2021](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)).
- In customer workloads, "**almost 100% of the time** is spent in executing the UDF" for simple calling queries ([same](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)).
- Microsoft's launch example went from **29 min 11 s without inlining to 1.6 s with it** ([Microsoft](https://learn.microsoft.com/en-us/archive/blogs/sqlserverstorageengine/introducing-scalar-udf-inlining)).

How often inlining applies in practice is not known precisely. The best figures are upper bounds:

- The 2017 research prototype could handle **51,047 of 85,329 scalar UDFs (59.8%)** in the 100 most UDF-heavy Azure databases.
- It could inline **more than 70%** of UDFs in 10,526 databases with more than 50 UDFs each.
- It reached 85% and 92.5% in two customer workloads.

Source: [Froid](https://ar5iv.labs.arxiv.org/html/1712.00498). The prototype already refused GETDATE() and loops. The shipping feature then added blocking rules through SQL Server 2019 CU2, CU4, CU5, CU6, CU11, CU19, CU20 and CU26 and several 2022 CUs, alongside a long run of fixes for wrong results and access violations ([KB 4538581](https://support.microsoft.com/help/4538581); [Microsoft Learn](https://learn.microsoft.com/en-us/sql/relational-databases/user-defined-functions/scalar-udf-inlining)). Microsoft publishes no figure for the share of real UDFs with `is_inlineable = 1`. In 2021 it reported only that queries benefiting number "in the millions" daily ([Tech Community](https://techcommunity.microsoft.com/blog/azuresqlblog/scalar-udf-inlining-now-available-on-azure-sql/2728372)).

This report's inference is that somewhat fewer than 60% of production UDFs are inlinable today, and that the true figure is unknown. Brent Ozar's advice stands: "If you have scalar functions with anything but a SELECT in it, you should probably stop holding out hope that SQL Server 2019 is going to save you" ([Ozar](https://www.brentozar.com/archive/2020/06/sit-down-we-need-to-talk-about-your-scalar-functions)).

The project's UDFs are realistic examples of non-inlinable functions. Erik Darling showed that even a GETDATE() assigned to a variable and never used blocks inlining ([Darling](https://erikdarling.com/?p=976)). Microsoft's Fabric guidance tells developers to pass GETDATE() in as a parameter instead ([Fabric blog](https://blog.fabric.microsoft.com/en-au/blog/how-to-make-your-sql-scalar-user-defined-function-udf-inlineable-in-microsoft-fabric-warehouse)).

The GETDATE() default is a deliberate choice here, but it is not the only thing blocking inlining:

- **fn_is_active** has two RETURN statements, which has blocked inlining since 2019 CU5. It would stay non-inlinable even without GETDATE().
- **fn_is_admission** follows a common pattern: a lookup against a business-rules table with effective dates.
- Epic itself ships helper functions, such as `fn_Get_Date_Params`, but the only source for this is low-confidence ([codepal.ai](https://codepal.ai/chat/query/33VQPdVE/sql-query-optimization-techniques-guide)).

## Row-by-row code survives where the logic feels sequential

Cursors and WHILE loops are a minority pattern, but a common one. In 6,682 objects from seven real customer workloads under NDA, **about 11% of stored procedures, 7% of UDFs and 8% of triggers contain at least one loop**, and 33% of procedures contain an INSERT ([Gupta & Ramachandra](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)). Microsoft found **more than 77,294 cursors declared inside UDFs** across about 5,720 Azure databases. Its researchers explain the habit plainly: "a cursor loop is the preferred choice for developers who are not SQL experts" ([Aggify](https://ar5iv.labs.arxiv.org/html/2004.05378)).

Nothing in SQL Server rewrites these loops. Aggify was a research prototype, and it explicitly excludes loops that modify database state, which is exactly what an INSERT loop does ([Aggify](https://ar5iv.labs.arxiv.org/html/2004.05378); [MSR](https://www.microsoft.com/en-us/research/project/aggify/)). How often code commits on every row or every entity is unmeasured. The nearest analogue is Android database writes inside loops with per-statement autocommit, where fixing them saved **25–90%** of runtime or energy ([Lyu et al., ISSTA 2018](https://solar.cs.ucl.ac.uk/appoptimization.github.io/publications/LLH2018)).

Healthcare has a documented example. A 30-day readmission script built on a nested cursor that "works on one patient at a time" was rewritten with window functions, and even the rewrite kept a WHILE loop for the chained-window rule ([Cao](https://wenleicao.github.io/Solve_Readmission_Issue_with_Windows_Analytic_Function)). A cursor that builds patient-month snapshots is therefore realistic legacy code.

Correlated subqueries for "value as of date" are mainstream practice, not fringe. Forum answers to "closest prior lab per patient" recommend `OUTER APPLY (SELECT TOP 1 … ORDER BY date DESC)` with a (patient, date) index ([SQLServerCentral](https://www.sqlservercentral.com/?p=3939125)). Correlated subqueries are also among the hardest SQL concepts for students, at about **41% success** ([Taipalus & Perälä](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)). Changing a subquery to a join fixed 6 of 140 web-app performance bugs ([Shao et al.](https://par.nsf.gov/servlets/purl/10277614)). Window functions "consistently outperform" correlated subqueries for running and offset calculations ([Red Gate](https://www.red-gate.com/simple-talk/databases/sql-server/window-functions-in-sql-server-part-3-questions-of-performance/)).

No source in the research measured the cost of TOP 1 … ORDER BY vs MAX. With a supporting index both are cheap. TOP 1 is a weak anti-pattern, and the project's own efficient/04 still uses it. The project's experience suggests index coverage matters more: TOP 1 ordered on a tie-break column the index did not cover caused **113,603 tiny sorts and about 40 s of CPU**.

## The optimizer already removes most of the cost of four style smells

SELECT \* is the most likely pattern of all, as the code-mining figures above show, and it has real costs. In Muse et al.'s manual check, **at least 70% of SELECT \* instances fetched three or more unused columns** ([Muse et al.](https://ar5iv.arxiv.org/html/2201.02215)). Wide reads also stop narrow covering indexes from being useful. SELECT INTO itself is ordinary: the old locking concern predates SQL Server 2005, and Redgate still endorses it for temp tables ([Redgate](https://documentation.red-gate.com/codeanalysis/code-analysis-for-sql-server/performance-rules)).

The remaining smells are cheap to detect from text, so linters catch them: Redgate PE013 (COUNT vs EXISTS), ST001 (comma joins), BP005 (SELECT \*) ([Redgate](https://documentation.red-gate.com/codeanalysis/code-analysis-for-sql-server/best-practice-rules)). The same tools concede that the optimizer often removes the cost:

- **COUNT(\*) > 0** has been "converted to an EXISTS test by the optimizer" since SQL Server 2005 ([Ward Pond, Microsoft](https://learn.microsoft.com/en-us/archive/blogs/wardpond/if-exists-select-vs-if-select-count1-0)). Redgate's tests found identical I/O and plans on 2005–2014 for correlated forms, with a caveat for complex queries ([Redgate](https://www.red-gate.com/hub/product-learning/sql-prompt/finding-correlated-rows-using-exists-or-count/)). The ORM analogue is widespread: Rails `any?` used where `exists?` would do appeared **42 times in 9 of 12 applications** ([Yang et al., ICSE 2018](https://par.nsf.gov/servlets/purl/10067547)).
- **Comma inner joins** produce "identical execution plans" ([Phil Factor](https://www.red-gate.com/de/hub/product-learning/hub/finding-code-smells-using-sql-prompt-old-style-join-syntax-st001/)). Their real risk is correctness. Missing join predicates were the most common semantic bug in Stack Overflow SQL, at a **5.98% median** ([Ion, TU Delft](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)).
- **DISTINCT** is skipped only when the optimizer can prove at compile time that duplicates are impossible, for example through a primary key ([SQL Server 2012 Unleashed](https://www.oreilly.com/library/view/microsoft-sql-server/9780133408539/ch31lev2sec20.html)). Unnecessary complications such as extra DISTINCTs appear in **5–46% of student final answers per exercise** ([Taipalus & Perälä](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)). Narrow detectors found few in professional code; SQLCheck reported only 4.

The insert-all-then-UPDATE shape has no prevalence data at all. Its cost is the second write pass, which the optimizer cannot remove.

## The benchmark matches the external evidence, with one correction

The project's measured gaps (SQL Server 2022 CU16, compatibility level 160, 1,183 patients, warm cache) follow the same order as the external evidence. **03_utilization (158.4x)** and **04_clinical (23.4x)** are dominated by non-inlinable UDFs:

- fn_days_between ran **28.2 million times per run** at 0.82 µs of its own CPU per call.
- fn_is_active ran **9.0 million times**.
- Adding fn_is_admission alone took 03 from 25 s to 66 s, about 40 µs per call. That is well above the 4.9 µs the function statistics report.
- The inefficient plans used about one core (0.9 ms of CPU per ms of wall time) versus 3.1–3.4 cores for the efficient ones.

In run E, before the UDFs were added, inefficient 03 and 04 were only about **3.6x and 1.8x** slower (1,314 vs 365 ms; 1,495 vs 823 ms). The file versions differed, so these ratios are approximate. Even so, correlated subqueries and the predicates that block seeks account for a single-digit multiple, while per-row UDFs account for the remaining two orders of magnitude. This matches Froid's reported **5x–1000x** gains from inlining.

02_snapshots (14x) confirms that commit frequency, not the cursor, dominates row-by-row work. The same 113,603 rows took about 12 minutes with a commit per INSERT, 4.0 s with a commit per patient, and 0.8–2.5 s in one transaction. Docker for Windows' slow log flushes inflate the first figure.

05_labels (1.2x) fits the expected neutralization:

- COUNT(\*) > 0 becomes a semi-join.
- slow.admissions is a heap with no index, so CONVERT on a.PATIENT and DATEADD on START lose no seek.
- The UPDATE pass touches only 1,718 rows (1.5%).
- The efficient version does 7x more logical reads and is still faster.

06_training_set (1.6x) needs one correction to the "neutralized" reading. Comma joins plausibly add no cost. DISTINCT, however, is probably *not* removed: the slow.\* tables are heaps created by SELECT INTO with no keys, so the optimizer cannot prove the rows are unique. The DISTINCT is just cheap, because ORDER BY 1, 2 requires a sort anyway. This is an inference; the plan was not inspected. In addition, about 0.9 s of each 06 run is shared client transfer. The server-side gap is roughly **1.2 s vs 0.4 s, about 3x**, made up of the CONVERT on p.Id, joins over heaps, 113,603 fn_age_years calls and a serial plan.

Each pattern in the project is realistic on its own. The exaggeration is in how they are combined:

- **Too dense.** Four correlated subqueries per row, each calling two non-inlinable UDFs on every encounter, is denser than typical production code. The 158x figure is best read as the cost of UDFs in tight per-row loops, not of a typical query.
- **Softened in two places.** Two patterns are *milder* than real code would be. The project moved the GUID conversion to the safe side of the comparison, and it commits per patient rather than per row. In both cases the realistic version was unrunnable within the benchmark budget.
- **ISNULL is barely present.** Pattern 7 appears only inside a UDF, not as a query predicate.
- **Small dataset.** The 1,183-patient dataset understates how per-row costs grow, since they scale with rows times rows-per-patient.

## Conclusion

How often a pattern appears and how much it costs are inversely related. The patterns with the most measured prevalence and the most linter rules (SELECT \*, COUNT > 0, comma joins, DISTINCT) are the ones the optimizer handles or that cost little. The patterns that cost the most are scalar UDFs, conversions or functions on the indexed side of a predicate, and per-row commits. Text linters do not catch them, Microsoft's automatic fixes skip them, and only Microsoft's telemetry or plan-cache tools find them. A healthcare team that relies on code review and on a SQL Server 2019+ upgrade will remove the cheap smells and keep the expensive ones. Inlining will not help any helper function that touches GETDATE(), uses multiple RETURNs, or meets one of roughly twenty other conditions.

For the project, the defensible claim is not "these ten patterns are everywhere". It is that per-row procedural work hidden behind tidy-looking set-based SQL, in the form of UDF calls, correlated probes and loop commits, is common in real SQL Server estates. That work is also the part modern SQL Server still cannot rewrite, which the 28-million-call result shows. The run C result also deserves emphasis: one CONVERT on the wrong side of an `=` turned seconds into hours. That kind of single-token difference is what practitioners most often find in production, and what no current tool fixes automatically.
