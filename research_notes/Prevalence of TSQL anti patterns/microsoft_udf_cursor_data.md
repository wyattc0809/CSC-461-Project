# Microsoft's Empirical Data on Scalar UDFs, Cursors/Loops and Procedural T-SQL in Real Workloads, and How Often Automatic Fixes Apply

Provenance labels used below:
- **[MS-MEASURED]**: Microsoft engineers or researchers measured it (Azure SQL Database telemetry/metadata, or NDA customer workloads).
- **[MS-DOC]**: Microsoft product documentation or KB article (rules and behavior, not prevalence).
- **[PRACTITIONER]**: an independent consultant's opinion or anecdote. These sources give no counts.

Retrieval note: Figures from Gupta & Ramachandra (PVLDB 2021) come from my own text extraction of the vldb.org PDF and were read directly. Figures from the Froid and Aggify papers were read from the ar5iv HTML renderings of the arXiv versions through a summarizing fetch tool, which quoted sentences and section numbers. They are very likely accurate but should be spot-checked against the PDFs before being quoted in a final paper. The vldb.org Froid PDF URL returned an unreadable binary through the fetch tool.

---

## Q1. Froid (Ramachandra et al., PVLDB 11(4), 2017): how many Azure SQL databases use scalar UDFs, how many UDFs exist, and what fraction is inlinable?

### Takeaway
Froid's 2017 analysis of Azure SQL Database reports "tens of millions" of T-SQL UDFs with "billions of daily invocations." Among the 100 databases with the most UDFs, the research prototype could handle 59.8% of scalar UDFs (51,047 of 85,329). In 10,526 databases with more than 50 UDFs each, it could inline more than 70%. Froid itself refused UDFs that call GETDATE() and UDFs with loops, and the shipped product later added more restrictions (see Q3). So these percentages are an upper bound on eligibility in practice.

### Cited Findings
- Citation: K. Ramachandra, K. Park, K. V. Emani, A. Halverson, C. Galindo-Legaria, C. Cunningham, "Froid: Optimization of Imperative Programs in a Relational Database," PVLDB 11(4): 432-444, Dec 2017 (VLDB 2018). arXiv:1712.00498. — [arXiv/ar5iv](https://ar5iv.labs.arxiv.org/html/1712.00498); [VLDB PDF](https://www.vldb.org/pvldb/vol11/p432-ramachandra.pdf)
- [MS-MEASURED] Introduction: there are "tens of millions of Transact-SQL (T-SQL) UDFs in use today in the Microsoft Azure SQL Database service," "with billions of daily invocations." — [Froid, Sec. 1](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED] Sec. 8.1, the top 100 Azure SQL databases ranked by number of UDFs: "Cumulatively, these 100 databases had 85329 scalar UDFs, out of which Froid was able to handle 51047 (59.8%)." "The UDFs that could not be transformed contained constructs not supported by Froid." — [Froid, Sec. 8.1](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED] Sec. 8.1: there are "10526 customer databases with more than 50 UDFs each, where Froid can inline more than 70% of the UDFs." — [Froid, Sec. 8.1](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED] Sec. 8.1: "The sizes of these UDFs range from a single line to 1000s of lines of code." — [Froid, Sec. 8.1](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED] Two proprietary customer workloads (Table 3):
  - W1 has 178 scalar UDFs, of which 151 (85%) are Froid-optimizable. Lines of code: average 21, minimum 6, maximum 113.
  - W2 has 93 scalar UDFs, of which 86 (92.5%) are optimizable. Lines of code: average 26, minimum 7, maximum 169.
  - "The largest case in W2 resulted in more than 300 imperative statements being transformed into a single expression, having more than 7000 nodes."
  - Source: [Froid, Sec. 8.1, Table 3](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED] Performance on those workloads:
  - "We observe improvements in the range of 5x-1000x across both workloads."
  - "In total, there were 5 UDFs that showed no improvement or performed slightly worse due to Froid."
  - Froid "reduces the CPU time by 1-3 orders of magnitude for all UDFs."
  - About 3,300 logical reads with Froid versus close to 5 million without it, on 1 GB TPC-H with a cold cache.
  - Source: [Froid, Secs. 8.2.5, 8.3](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED] Loops: "we found that scalar UDFs with loops are quite rare." Loop support was therefore disabled. Cursor-loop algebrization was only prototyped. — [Froid, Sec. 4.2.1](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-MEASURED/design] Non-deterministic intrinsics: UDFs can call functions "such as GETDATE()". An inlined version "may invoke the intrinsic function once-per-query instead of once-per-tuple," so "we disable transforming such UDFs." — [Froid, Sec. 7.4](https://ar5iv.labs.arxiv.org/html/1712.00498)
- Other Froid exclusions:
  - Very large UDFs (thousands of lines) may not be transformed, and deeply nested or recursive UDFs may be only partly inlined (Sec. 7.2).
  - Table-valued functions are out of scope (Secs. 2, 8.2.5).
  - Source: [Froid](https://ar5iv.labs.arxiv.org/html/1712.00498)
- [MS-DOC] The 2018 Microsoft engineering blog that launched the feature (SQL Server 2019 CTP 2.1) gives a TPC-H 10 GB CCI example: 1.6 s without a UDF, 29 min 11 s with an un-inlined UDF, and 1.6 s with inlining. It also says that "if a scalar UDF is invoked only a few times in the query, then inlining might not lead to any gains." — [Introducing Scalar UDF Inlining (archived MS blog, 2018-11-07)](https://learn.microsoft.com/en-us/archive/blogs/sqlserverstorageengine/introducing-scalar-udf-inlining)
- [MS-MEASURED] Azure rollout post (Pooja Kamath, Sep 7, 2021): "we see the count of queries taking tangible advantage of the feature on a daily basis is in the millions." It also says "A fairly broad set of scalar UDFs are inlineable currently" and acknowledges "a few narrowly scoped issues post SQL 2019." — [Tech Community: Scalar UDF Inlining now available on Azure SQL](https://techcommunity.microsoft.com/blog/azuresqlblog/scalar-udf-inlining-now-available-on-azure-sql/2728372)

### Inferences
- About 40% of scalar UDFs in the heaviest-UDF Azure databases (85,329 − 51,047 = 34,282) could not be handled even by the research prototype. Non-inlinable UDFs are therefore common in production, not exotic.
- The 59.8% and >70% figures measure Froid as it was in 2017. The product later added about 20 more blocking rules through CUs (Q3). Real eligibility in today's SQL Server is probably lower than these numbers, but no newer Microsoft figure was found.
- The student's GETDATE()-dependent UDFs fall into a category that Froid (Sec. 7.4) and the shipping product (Q3) both exclude by design. A UDF doing a per-call table lookup with SELECT TOP 1 would by itself be the kind of multi-statement UDF Froid was built to inline, so GETDATE() is the deciding factor.
- "Tens of millions" of UDFs (2017) versus 627 million UDFs (2021, Q2) suggests either strong growth or different counting methods. Microsoft does not reconcile the two figures.

### Gaps
- Froid does not break the 40% non-inlinable share down by blocking construct. It does not say what fraction is due to GETDATE()/time-dependent intrinsics, loops, table variables and so on.
- Froid does not report what fraction of all Azure SQL databases contain any scalar UDF. It gives only absolute counts for the top-100 and >50-UDF cohorts.
- I found no Microsoft figure for the share of production UDF *invocations* that are inlined today, beyond "millions" of queries per day.

---

## Q2. Aggify (SIGMOD 2020) and related Microsoft work: how common are cursor loops and other procedural constructs in real workloads?

### Takeaway
Microsoft found 77,294+ cursor declarations inside UDFs across about 5,720 Azure SQL databases that use UDFs (Aggify, 2020). The 2021 PVLDB study of 6,682 objects from 7 NDA customer workloads found about 11% of stored procedures, 7% of UDFs and 8% of triggers contain at least one loop (cursor or WHILE). It found 33% of stored procedures contain an INSERT. Azure SQL Database hosts about 1.77B stored procedures, 627M UDFs and 173.5M triggers. Aggify cannot rewrite loops that modify database state, so a cursor loop doing INSERTs cannot be fixed automatically.

### Cited Findings
- Citation: S. Gupta, S. Purandare, K. Ramachandra, "Aggify: Lifting the Curse of Cursor Loops using Custom Aggregates," ACM SIGMOD 2020. Extended technical report: arXiv:2004.05378 ("Optimizing Cursor Loops in Relational Databases"). — [MSR PDF](https://www.microsoft.com/en-us/research/uploads/prod/2020/08/Aggify-SIGMOD2020.pdf); [arXiv/ar5iv](https://ar5iv.labs.arxiv.org/html/2004.05378)
- [MS-MEASURED] "We considered about 5720 databases in Azure SQL Database" that use UDFs, and "we came across more than 77,294 cursors being declared inside UDFs." "Aggify can be used to rewrite all these cursor loops." Method: "scripts that analyze the database metadata"; "We did not have access to manually examine the source code of these propreitary UDFs." — [Aggify TR, Sec. 10.2](https://ar5iv.labs.arxiv.org/html/2004.05378)
  - Caveat: the claim that all of them are rewritable comes from metadata scripts, not manual inspection.
- [MS-MEASURED, open-source apps] Share of loops that are cursor loops (Table 1):

  | Application | While loops | Cursor loops | Aggify-able |
  |---|---|---|---|
  | RUBiS | 16 | 14 (87.5%) | 14 |
  | RUBBoS | 41 | 14 (34%) | 14 |
  | Adempiere (ERP, ~25 files examined) | 127 | 109 (85.8%) | more than 80 |

  — [Aggify TR, Sec. 10.2, Table 1](https://ar5iv.labs.arxiv.org/html/2004.05378)
- [MS-MEASURED] Speedups on loops L1–L8 from customer workloads W1–W3: "improvements in most cases, ranging from 2x to 22x." Data was synthetic because "we did not have access to the data." — [Aggify TR, Sec. 10.3.3](https://ar5iv.labs.arxiv.org/html/2004.05378)
- [MS-RESEARCH claim] Why developers write cursors: "using simple row-by-row operations is often much more intuitive and easier for most developers." "a cursor loop is the preferred choice for developers who are not SQL experts." — [Aggify TR, Secs. 1, 2.1](https://ar5iv.labs.arxiv.org/html/2004.05378)
- Key limitation for the student's pattern: loops that write to the database "cannot be transformed by Aggify, since aggregates by definition cannot modify database state." "Operations that may change the persistent state of the database" are unsupported. — [Aggify TR, Secs. 4.1–4.2](https://ar5iv.labs.arxiv.org/html/2004.05378)
- Aggify is a research prototype. The MSR project page says "the research project has concluded" and is kept for archival purposes. — [MSR Aggify project](https://www.microsoft.com/en-us/research/project/aggify/)
- Citation: S. Gupta, K. Ramachandra, "Procedural Extensions of SQL: Understanding their usage in the wild," PVLDB 14(8): 1378–1391, 2021, doi:10.14778/3457390.3457402. — [VLDB PDF](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] Azure SQL Database object counts, Figure 1 (2021):

  | Object type | Count | Share |
  |---|---|---|
  | Stored procedures | 1.77B | 69% |
  | UDFs | 627M | 24% |
  | Triggers | 173.5M | 7% |

  "these procedures result in multiple billions of daily invocations; Figure 1 only shows the number of defined procedures." — [Gupta & Ramachandra 2021, Sec. 3, Fig. 1](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] Study population: "6682 objects from 7 diverse, proprietary real workloads (under NDA)." Workloads:
  - W1 configuration management system: 3,770 objects
  - W2 incident management: 845
  - W3 document management: 625
  - W4 ecosystem inventory: 575
  - W5 retail: 345
  - W6 CRM: 296
  - W7 supply chain: 226

  The authors analyzed "all the objects that we could gain access to from these 7 randomly chosen workloads." — [2021, Sec. 3.1, Table 1](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] Loops: "roughly 11% procedures, 7% UDFs and 8% triggers contain at-least one loop (cursor/while)." — [2021, Sec. 3.3.3](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] Control flow:
  - 55% of stored procedures, 37% of UDFs and 44% of triggers have at least one IF block.
  - 21% of stored procedures, 11% of UDFs and 13% of triggers have a nested IF.
  - Maximum IF nesting depth is 90 in stored procedures, 8 in UDFs and 7 in triggers.
  - Source: [2021, Sec. 3.3.3](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] DML and SET:
  - "33% of stored procedures contain at-least one INSERT statement, 15% contain at-least one DELETE statement and 22% contain at-least one UPDATE statement." For triggers the figures are 40% INSERT, 41% DELETE and 28% UPDATE.
  - 42% of stored procedures and 27% of UDFs have at least one SET statement.
  - Source: [2021, Secs. 3.3.5–3.3.6](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] Size and complexity (Table 3), given as average / 90th percentile / maximum:

  | Feature | Stored procedures | UDFs | Triggers |
  |---|---|---|---|
  | Statements | 13.09 / 30 / 343 | 5.12 / 11 / 74 | 4.47 / 10 / 62 |
  | Cyclomatic complexity | 4.85 / 11 / 146 | 2.87 / 6 / 182 | not captured in notes |
  | Table references | 6.47 / 14 / 343 | 2.70 / 7 / 162 | 6.79 / 14.6 / 64 |

  Also: "many stored procedures and UDFs are computation-oriented – without SQL statements in their definition." — [2021, Sec. 3.3, Table 3](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED] Standard benchmarks under-represent procedures: TPC-H, TPC-DS, SSB and JOB "do not include UDFs or stored procedures." TPC-C/E's procedures are "an under-representation of both the number and complexity of procedures in real workloads." Conclusion: "procedural extensions are quite widely used." — [2021, Sec. 1](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- [MS-MEASURED, benchmark experiment] Even a simple UDF can dominate a query. With a simple calling query, "almost 100% of the time is spent in executing the UDF." "more than 70% of the time was spent in the UDF when executing over 100k rows" with a complex calling query. — [2021, Sec. 5](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf)
- The authors' SQL-ProcBench benchmark, derived from these workloads, deliberately includes procedures that "update promotion table in a loop" and do a "delete using cursor loop," as well as triggers with "multiple deletes in cursor loop." This shows Microsoft considers such patterns representative. — [2021, Tables 5–6](https://www.vldb.org/pvldb/vol14/p1378-ramachandra.pdf); [SQL-ProcBench GitHub](https://github.com/microsoft/SQL-ProcBench)

### Inferences
- Cursor or WHILE loops are a minority pattern but far from rare. About 1 in 9 stored procedures in real enterprise workloads contains one. Applied to Azure's ~1.77B stored procedures, that would be on the order of 190M procedures with loops. This is my extrapolation, not a Microsoft figure, and the 7-workload sample may not represent all of Azure.
- Froid (2017) says loops in *scalar UDFs* are "quite rare." The 2021 study finds 7% of UDFs contain a loop. Both can be true: 7% is a minority.
- The student's cursor + nested WHILE + single-row INSERT pattern is exactly the class that no Microsoft automatic optimization addresses. Aggify excludes state-modifying loops, and SQL Server ships no cursor-rewriting feature. A slow cursor in production stays slow unless a human rewrites it.

### Gaps
- The 2021 paper collected "Begin transaction, Commit, Abort" as features (Table 2), but the extracted text did not report their frequencies. I could not find Microsoft data on how often procedures commit inside loops (per-row or per-entity commits).
- I found no Microsoft figure separating cursor loops from WHILE loops within the 11% / 7% / 8% loop prevalence.
- I did not verify related work separately: Simhadri et al. (ICDE 2014, UDF decorrelation), Emani et al. (DBridge/Cobra), and Hirn & Grust (PL/SQL compilation). As far as I know, none of them reports production prevalence statistics, but this was not checked.

---

## Q3. Microsoft Learn and KB 4538581: which scalar UDFs are eligible for inlining, and how did SQL Server 2019 CUs shrink eligibility?

### Takeaway
Current documentation lists about 20 definition-level requirements and 8 calling-context requirements. Inlining is ruled out whenever the UDF "invoke[s] any intrinsic function that is either time-dependent (such as GETDATE())." Many requirements were added after release, in SQL Server 2019 CU2, CU4, CU5, CU6, CU11, CU19, CU20 and CU26 and in SQL Server 2022 CUs. KB 4538581 also lists a long series of wrong-result, access-violation and out-of-memory fixes. Microsoft publishes no figure for what share of real UDFs these rules exclude.

### Cited Findings
- [MS-DOC] Allowed constructs: DECLARE, SET, SELECT with variable assignment, IF/ELSE, a single RETURN (since 2019 CU5), nested UDF calls, EXISTS and IS NULL. — [Microsoft Learn: Scalar UDF Inlining (ms.date 2026-11-10)](https://learn.microsoft.com/en-us/sql/relational-databases/user-defined-functions/scalar-udf-inlining)
- [MS-DOC] Definition requirements. Each must hold. The CU in brackets is when the restriction was added.
  - "The UDF doesn't invoke any intrinsic function that is either time-dependent (such as GETDATE()) or has side effects (such as NEWSEQUENTIALID())." Footnote: "Intrinsic functions whose results depend upon the current system time are time-dependent."
  - Uses EXECUTE AS CALLER.
  - No table variables or table-valued parameters.
  - Not natively compiled.
  - No user-defined types.
  - No signatures.
  - Not a partition function.
  - No CTEs.
  - No intrinsics such as @@ROWCOUNT [CU2].
  - No aggregate functions passed as parameters [CU2].
  - No built-in views such as OBJECT_ID [CU2].
  - No XML methods [CU4].
  - No SELECT with ORDER BY unless it uses TOP 1 [CU4].
  - No SELECT that assigns with ORDER BY [CU4].
  - No multiple RETURN statements [CU5].
  - No STRING_AGG [CU5].
  - No remote tables [CU6].
  - No encrypted columns [CU11].
  - No WITH XMLNAMESPACES [CU11].
  - "If the UDF definition runs into thousands of lines of code, SQL Server might choose not to inline it."
  - SELECT with variable accumulation is not inlined (for example, SELECT @val += col1).

  — [Microsoft Learn](https://learn.microsoft.com/en-us/sql/relational-databases/user-defined-functions/scalar-udf-inlining)
- [MS-DOC] Calling-context requirements:
  - The UDF is not used in ORDER BY.
  - The UDF is not used in GROUP BY.
  - No DISTINCT together with ORDER BY when the UDF is in the select list.
  - The UDF is not called from a RETURN statement [CU5].
  - The calling query has no CTEs [CU11].
  - The calling query uses no GROUPING SETS, CUBE or ROLLUP [CU6].
  - No variable that is used as a UDF parameter is also assigned in the query [CU6].
  - The UDF is not used in a computed column or check constraint.

  — [Microsoft Learn](https://learn.microsoft.com/en-us/sql/relational-databases/user-defined-functions/scalar-udf-inlining)
- [MS-DOC] `sys.sql_modules.is_inlineable` "is derived from the constructs found inside the UDF definition. It doesn't check whether the UDF is in fact inlineable at compile time." Also: "If a scalar UDF is inlineable, it doesn't imply that it's always inlined." Inlining requires database compatibility level 150 or higher and can be disabled per database, per query or per function. — [Microsoft Learn](https://learn.microsoft.com/en-us/sql/relational-databases/user-defined-functions/scalar-udf-inlining)
- [MS-DOC] Microsoft Fabric Warehouse adds an "Expression Block inlining" technique that "supports procedural constructs such as WHILE loops and multiple RETURN statements, supports time-dependent built-ins." This applies to Fabric, not to SQL Server or Azure SQL Database. — [Microsoft Learn](https://learn.microsoft.com/en-us/sql/relational-databases/user-defined-functions/scalar-udf-inlining)
- [MS-DOC] KB 4538581, "FIX: Scalar UDF Inlining issues in SQL Server 2022 and 2019." Cases where inlining is now *blocked*, by CU:
  - 2019 CU2: @@ROWCOUNT and similar intrinsics; aggregate parameters; built-in views.
  - 2019 CU4: XML methods; ORDER BY without TOP 1; assignment with ORDER BY.
  - 2019 CU5: multiple RETURNs; UDF called from RETURN; STRING_AGG.
  - 2019 CU6: remote tables; GROUPING SETS/CUBE/ROLLUP; assigned parameter variables.
  - 2019 CU11: encrypted columns; WITH XMLNAMESPACES; CTEs in the calling query.
  - 2022 CU1 / 2019 CU19: temp tables or synonyms for temp tables.
  - 2022 CU4 / 2019 CU20: SELECT DISTINCT with multiple assignment columns.
  - 2022 CU7: TABLESAMPLE PERCENT with multiple assignments.
  - 2022 CU12 / 2019 CU26: INSERT on a table referenced by an indexed view that contains a UDF.

  — [KB 4538581](https://support.microsoft.com/help/4538581)
- [MS-DOC] KB 4538581 bug *fixes* include:
  - "Out-of-memory conditions and memory leaks occur because of very large scalar UDFs" (CU2).
  - "UDF invocation that has many scalar expression re-evaluations can cause a non-yielding scheduler error" (CU7).
  - "Permission errors occur if views invoke inlined UDFs" (CU9).
  - "After you upgrade to CU9, an access violation occurs if an object invokes a scalar inlineable UDF" (CU11).
  - "Scalar UDF returns results in different date and time formats when the Scalar UDF Inlining feature is turned on" (2022 CU3 / 2019 CU20).
  - "Memory corruption occurs in sqllang.dll!CProchdr::FDeriveInlineabilityOfScalarUdf" (2022 CU12 / 2019 CU26).
  - "Incorrect results occur because of the combination of Scalar UDF Inlining and OPTION (RECOMPILE)" (2022 CU17 / 2019 CU31).

  — [KB 4538581](https://support.microsoft.com/help/4538581)

### Inferences
- The fixes continued for years: blocking rules and correctness fixes still appear in 2019 CU31 and 2022 CU17. The eligible set in the shipping product has shrunk compared with the 2017 Froid prototype, which is why Froid's 59.8% / >70% figures should be treated as optimistic.
- The student's UDFs:
  - GETDATE() in the body makes them non-inlineable on every SQL Server and Azure SQL version (rule present in Froid, at RTM, and now).
  - A SELECT TOP 1 ... ORDER BY rules lookup is allowed by itself (the CU4 rule permits ORDER BY together with TOP 1).
  - Wrapping the call in a correlated subquery is not itself a blocker, unless the calling query also uses a CTE (blocked since CU11), GROUP BY/ORDER BY on the UDF, and so on.
- Unverified: T-SQL function parameter defaults are expected to be constants. If so, a "default to GETDATE()" pattern is most likely written as `IF @d IS NULL SET @d = GETDATE()` in the body. Either way it is a time-dependent intrinsic in the UDF, and Erik Darling shows that even an assigned but unused GETDATE() blocks inlining (Q4).

### Gaps
- Microsoft does not publish the share of real-world UDFs with `is_inlineable = 0`, or any breakdown by blocking rule (GETDATE, table variables, multiple RETURNs and so on).
- I found no Microsoft estimate of how much the post-RTM CU restrictions reduced the eligible share.

---

## Q4. What do practitioners report about scalar UDFs, cursors and inlining in practice?

### Takeaway
Well-known SQL Server consultants treat scalar UDFs and cursors as routine findings in client code and warn against relying on inlining. None of them publishes counts, so this is qualitative anecdote that corroborates Microsoft's measured prevalence.

### Cited Findings
- [PRACTITIONER] Brent Ozar, "Sit Down. We Need to Talk About Your Scalar Functions" (June 25, 2020), written after the CU2/CU4/CU5 restrictions:
  - "If you have scalar functions with anything but a SELECT in it, you should probably stop holding out hope that SQL Server 2019 is going to save you."
  - Microsoft is "having to deal with functions that shouldn't have ever passed a code review."
  - He predicted "By the time CU9 comes out, I'm kinda expecting scalar function inlining to be disabled altogether." That prediction did not come true: the feature remains enabled and is on by default in Azure SQL (see Q1).
  - He gives no counts.
  - Source: [brentozar.com](https://www.brentozar.com/archive/2020/06/sit-down-we-need-to-talk-about-your-scalar-functions)
- [PRACTITIONER] Erik Darling, "SQL Server 2019: What Kind Of Scalar Functions Can't Be Inlined?" (Apr 5, 2019):
  - "If you use GETDATE in the function, it can't be inlined."
  - He tests GETDATE() computed once into a variable ("But no.") and a version that assigns GETDATE() to a variable that is never used ("Still no.").
  - His fix is to rewrite the function as an inline table-valued function.
  - Source: [erikdarling.com](https://erikdarling.com/?p=976)
- [MS-DOC/Fabric] Microsoft's Fabric guidance on making UDFs inlineable recommends passing GETDATE() and similar values in as parameters. — [Fabric blog: How to make your SQL scalar UDF inlineable](https://blog.fabric.microsoft.com/en-au/blog/how-to-make-your-sql-scalar-user-defined-function-udf-inlineable-in-microsoft-fabric-warehouse)
- [PRACTITIONER] Cursors:
  - Aaron Bertrand's SQLPerformance article on cursor options argues that default cursor options are often a poor choice and should be overridden, typically with LOCAL FAST_FORWARD. That recommendation comes from a secondhand summary and was not verified against the original. — [sqlperformance.com: What impact can different cursor options have?](https://sqlperformance.com/2012/09/t-sql-queries/cursor-options)
  - Brent Ozar's "The Curse of Cursor Options" (Nov 2018) covers the same topic. — [brentozar.com](https://www.brentozar.com/archive/2018/11/the-curse-of-cursor-options/)
  - Erik Darling reports a cursor taking about 120 ms with FAST_FORWARD versus about 70 minutes with default options on a 4-vCore Managed Instance. This figure comes from a search-result summary and the page was not fetched. — [erikdarling.com: Why does FAST_FORWARD make some cursors so much faster](https://erikdarling.com/?p=6137)

### Inferences
- Practitioner commentary agrees with Microsoft's measurements: scalar UDFs and cursors are widespread, and inlining is not a dependable fix for UDFs that contain anything beyond simple expressions or lookups.
- The student's specific choices (GETDATE() inside the UDF, a cursor with per-row INSERTs) are exactly the cases practitioners single out as untouched by SQL Server 2019+ automatic fixes.

### Gaps
- I found no practitioner source with *counts*, such as "X% of client databases we audit contain scalar UDFs or cursors." Tools like sp_BlitzCache flag these patterns, but no published aggregate statistics were found.
- I found no quantitative evidence, from Microsoft or practitioners, on how often production code commits per row or per entity inside loops (RBAR with per-iteration COMMIT). This remains a gap. The only indirect data is that 11% of procedures contain a loop and 33% contain an INSERT (Gupta & Ramachandra 2021), and the two cannot be combined into a joint frequency.
