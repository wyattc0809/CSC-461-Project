# Practitioner and Vendor Evidence on Prevalence and Cost of T-SQL Query Anti-Patterns

Scope note: about 20 search/fetch calls. Several primary pages (SSDT rule docs, SonarSource T-SQL rule pages, the dba.stackexchange "Cast to date" Q&A, the Kehayias 2010 plan-cache script post) could not be fetched in full. Those gaps are listed explicitly below. Measured data and opinion are labeled separately.

## Is there quantitative data on how often these patterns occur in real SQL Server workloads?

### Takeaway
There is very little true population data. The best source is Brent Ozar's SQL ConstantCare July 2020 snapshot of more than 3,000 monitored servers. In that snapshot, "Queries may have non-SARGable predicates" fired on about 1,057–1,076 servers (roughly a third) and "Query Slowed by Implicit Conversion" fired on 387 servers (roughly 13%). These are the only two of the student's patterns with measured, multi-server frequency counts. I found no population data for correlated scalar subqueries, TOP 1 vs MAX, COUNT(*) > 0, comma joins, redundant DISTINCT or SELECT INTO.

### Cited Findings
**Measured data (SQL ConstantCare, July 2020):**
- The scope is a single month. The post (dated 28 July 2020) says ConstantCare "analyzed over 3,000 of your SQL Servers this month." — [Brent Ozar, "What SQL ConstantCare® Has Been Finding In Your Servers Lately"](https://www.brentozar.com/archive/2020/07/what-sql-constantcare-has-been-finding-in-your-servers-lately/)
- Query-tuning findings, by number of servers affected:
  - "Queries may have non-SARGable predicates": 1,057 in the Query Tuning category list, 1,076 in the post's "Top 10 Overall" list. The post does not explain why the two numbers differ.
  - "Query with Missing Index Request": 709 (733 in the top 10)
  - "Compilation Timeout": 704
  - "Query Forced to Run Single-Threaded": 803 (819 in the top 10). The commentary links this to scalar functions.
  - "Joining to Table Valued Functions": 586
  - "Query Slowed by Implicit Conversion": 387
  - Source: [same post](https://www.brentozar.com/archive/2020/07/what-sql-constantcare-has-been-finding-in-your-servers-lately/)
- Server-level findings from the same post, for comparison: "Heap Needs to Be Rebuilt" 585; "Consider Enabling Query Store" 1,029; "Update Available" 1,696. — [same post](https://www.brentozar.com/archive/2020/07/what-sql-constantcare-has-been-finding-in-your-servers-lately/)
- The ConstantCare population reports continued through at least Spring 2026, but the search snippets did not show query-anti-pattern counts in them. Search results also report that Brent Ozar's team announced it is discontinuing SQL ConstantCare. — [Spring 2026 Population Report](https://www.brentozar.com/archive/2026/04/sql-constantcare-population-report-spring-2026/), [Population report category](https://www.brentozar.com/archive/category/sql-constantcare/sql-server-population-report). I did not fetch these pages to confirm the discontinuation.

**Tooling that detects these patterns at scale (no aggregate numbers published):**
- Jonathan Kehayias (SQLskills, 8 January 2010), "Finding Implicit Column Conversions in the Plan Cache." The script searches plan-cache showplan XML for implicit `CONVERT` nodes that apply to table columns. It is the standard way practitioners find these conversions, but it does not report frequencies. — [SQLskills](https://www.sqlskills.com/blogs/jonathan/2010/01/08/); copy of the script: [cnblogs](https://www.cnblogs.com/princessd8251/articles/3679614.html)
- sp_BlitzCache flags implicit conversions among resource-intensive cached plans and decodes the plan for the user. — [Brent Ozar, Implicit Conversion](https://www.brentozar.com/?p=16798); source code: [sp_BlitzCache.sql on GitHub](https://www.github.com/BrentOzarULTD/SQL-Server-First-Responder-Kit/blob/dev/sp_BlitzCache.sql)
- The optimizer raises the `PlanAffectingConvert` warning when a conversion blocks a seek, and the `ConvertIssue` warning for related non-SARGable or cardinality problems. — [Redgate Simple Talk, "Checking the plan cache warnings"](https://www.red-gate.com/simple-talk/databases/sql-server/t-sql-programming-sql-server/checking-the-plan-cache-warnings-for-a-sql-server-database/)
- Not every implicit conversion produces a warning. The warnings fire heuristically, when a conversion may affect cardinality estimates or seekability. — [Microsoft archived blog, "When do conversions generate conversion warnings"](https://learn.microsoft.com/cs-cz/archive/blogs/blogdoezequiel/when-do-conversions-generate-conversion-warnings-and-why-are-these-bad)
- Practitioner caveat: plan-cache scripts and warnings also report conversions that do not affect performance, so the hits need manual review. — [SQLServerCentral, "find query with implicit conversion in the plan cache"](https://www.sqlservercentral.com/blogs/find-query-with-implicit-conversion-in-the-plan-cache)

### Inferences
- From 1,057/"over 3,000", about 35% of monitored servers had at least one cached query with a possible non-SARGable predicate. From 387/"over 3,000", at most about 13% had an implicit-conversion finding serious enough to flag. These ratios are my own arithmetic; the post gives no exact denominator. ConstantCare users are self-selected, mostly smaller shops that pay for health checks, and the check looks only at expensive cached plans. So the figures are rough lower and upper bounds, not a random sample.
- On this evidence, non-SARGable predicates (YEAR(col), DATEDIFF on a column, ISNULL(col, …), RTRIM(col), CONVERT on a column) are the most common query-level anti-pattern in the student's list. Plan-affecting implicit conversions are common but about a third as frequent.

### Gaps
- I found no published Azure SQL Database Advisor, Intelligent Insights or automatic-tuning statistics that break findings down by anti-pattern. Microsoft publishes numbers for index recommendations and plan-regression correction, not for query-text anti-patterns.
- No Redgate "State of the Database Landscape" survey number was found for any of these query-level patterns. Those surveys cover DevOps and adoption topics.
- I found no data on how often SSDT rules SR0001–SR0016, SQL Prompt rules or SonarQube T-SQL rules fire on real codebases. The vendors publish rule lists but not hit rates.
- No measured frequency data for: correlated scalar subqueries in the SELECT list; TOP 1 … ORDER BY vs MAX; COUNT(*) > 0 vs EXISTS; comma joins; redundant DISTINCT; SELECT * INTO.

## Which patterns do well-known experts describe as common in production, and what do they say?

### Takeaway
Expert opinion that a pattern is common in production exists mainly for non-SARGable predicates (including ISNULL in WHERE) and implicit conversions. Kehayias called implicit conversions "a growing trend" in his tuning work, and Darling calls sloppy NULL handling "one of the most common problems I see." For comma joins, COUNT vs EXISTS and SELECT INTO, the sources treat the pattern as a legacy style or readability problem, not a common performance problem.

### Cited Findings
**Non-SARGable predicates (functions on columns, YEAR, DATEDIFF, RTRIM, CONVERT, ISNULL):**
- Brent Ozar lists "Wrapping columns in functions: ISNULL, COALESCE, LEFT, RIGHT, YEAR, etc." as making a predicate non-SARGable. His reasoning is that you cannot build an index on such an expression, so the query scans. — [Brent Ozar, "If You Can't Index It, It's Probably Not SARGable"](https://www.brentozar.com/?p=110468)
- Brent Ozar on whether non-SARGable predicates can ever seek: [Can Non-SARGable Predicates Ever Seek?](https://www.brentozar.com/archive/2018/06/can-non-sargable-predicates-ever-seek); on functions and indexes: [functions use indexes](https://www.brentozar.com/archive/2018/02/functions-use-indexes)
- Erik Darling (19 May 2021): "One of the most common problems I see is people getting lazy with checking for NULLs, or overly-protective about it." and "Something similar occurs when ISNULL is applied to the where clause." He argues that "The optimizer should be smart enough to figure out simple use of ISNULL", which means it currently is not. — [Erik Darling, "Things SQL Server vNext Should Address: ISNULL SARGability"](https://erikdarling.com/things-sql-server-vnext-should-address-isnull-sargability/)
- Darling has said for years that you should not use ISNULL in the WHERE clause. He also notes that FORCESEEK can work with ISNULL when the column is NOT NULL, because of ISNULL's non-ANSI special handling. — [Erik Darling, "A SARGability Riddle"](https://erikdarling.com/a-sargability-riddle/); see also [ISNULL, COALESCE, And Performance](https://erikdarling.com/isnull-coalesce-and-performance/)
- Darling's nuance: when selective predicates on leading index keys already filter most rows, whether a trailing predicate is SARGable matters much less. — [Erik Darling, "When Do Non-SARGable Predicates Not Cause Performance Problems"](https://erikdarling.com/category/indexing/page/15)
- Darling ran a whole blog series on SARGability, including "Why Implicit Conversions Aren't SARGable" and using dynamic SQL to fix catch-all queries. — [erikdarling.com SARGability category](https://erikdarling.com/category/sargability/page/2)

**Implicit conversions:**
- Jonathan Kehayias (SQLskills, 11 April 2013): "Implicit conversions seem to be a growing trend in the SQL Server performance tuning work" he was doing as a consultant. — [Kehayias, "Implicit Conversions that cause Index Scans"](https://www.sqlskills.com/blogs/jonathan/implicit-conversions-that-cause-index-scans/)
- A reader comment on that post (anecdote): fixing a jTDS JDBC driver setting so it stopped sending Unicode parameters "switched all index scans to seeks", because the tables used VARCHAR. This shows how ORMs and drivers create VARCHAR-column/NVARCHAR-parameter mismatches across a whole application. — [same post / search snippet](https://www.sqlskills.com/blogs/jonathan/implicit-conversions-that-cause-index-scans/)
- An SQLServerCentral author reports finding many implicit conversions during performance work (anecdote). — [SQLServerCentral](https://sqlservercentral.com/?p=45131)
- A Brent Ozar comment warns that type-conversion warnings "can be misleading" and are sometimes raised when there is no real problem. — [brentozar.com](https://www.brentozar.com/?p=134462)

**Old-style comma joins:**
- Aaron Bertrand's "Bad Habits to Kick" series lists old-style JOINs alongside SELECT * and omitting the schema prefix. In the 2009 post he names Microsoft's own sample code as the main reason people keep using the syntax. — [Aaron Bertrand, "Bad Habits to Kick: Old-style JOINs" (sqlblog, 2009; mirror)](https://letscooking.netlify.app/host-https-sqlblog.org/2009/10/08/bad-habits-to-kick-using-old-style-joins); series index: [LessThanDot](https://blogs.lessthandot.com/index.php/datamgmt/datadesign/series-of-bad-habits-to-kick-by-aaron-be/); book chapter: [SQL Server MVP Deep Dives Vol. 2, ch. 19](https://livebook.manning.com/book/sql-server-mvp-deep-dives-volume-2/chapter-19)
- In the comment thread a counterpoint is made, apparently by Bertrand himself (attribution inferred from the byline). It says comma joins "never [were] deprecated" and that the standard defines the other joins in terms of the comma. Only the `*=`/`=*` outer-join syntax is deprecated. — [same post](https://letscooking.netlify.app/host-https-sqlblog.org/2009/10/08/bad-habits-to-kick-using-old-style-joins)
- Phil Factor (Redgate, 20 December 2017) says SQL Prompt's ST001 rule catches comma joins in legacy code, and that "There are no advantages to leaving old-style join syntax in legacy code." He gives no frequency figure. — [Redgate, "Finding code smells using SQL Prompt: old-style join syntax (ST001)"](https://www.red-gate.com/de/hub/product-learning/hub/finding-code-smells-using-sql-prompt-old-style-join-syntax-st001/)

### Inferences
- The experts in the brief (Ozar, Darling, Kehayias, Bertrand) all write repeatedly about non-SARGable predicates and implicit conversions as production problems. That volume of writing is itself weak evidence that the patterns are common. The other patterns appear mostly in "bad habits" and style lists.

### Gaps
- I did not retrieve direct quotes on prevalence from Paul White, Itzik Ben-Gan, Kimberly Tripp, Grant Fritchey, Kendra Little or Gail Shaw in this session. Gail Shaw's "SARGable predicates" posts and Grant Fritchey's implicit-conversion posts are known to exist but were not fetched.
- I found no expert quote on how common correlated scalar subqueries in the SELECT list are (several per row), or "TOP 1 … ORDER BY instead of MAX".

## For each pattern, does it actually hurt performance in modern SQL Server, or does the optimizer neutralize it?

### Takeaway
The cost varies a lot by pattern:
- **Hurt for real:** YEAR(col), DATEDIFF(col, …), ISNULL(col, …), RTRIM(col) and a VARCHAR column compared with NVARCHAR under a SQL collation. These generally block index seeks and distort cardinality estimates.
- **Partly neutralized:** CAST(datetime AS date) and some type mismatches (Windows collation, conversions on the parameter side). These can still seek through "dynamic seek" / GetRangeThroughConvert, but estimates and residual work may get worse.
- **Mostly neutralized:** COUNT(*) > 0 (rewritten to EXISTS since SQL Server 2005), comma inner joins (identical plans) and DISTINCT on unique keys (the Distinct is removed). These are mainly style or readability problems.

### Cited Findings
**CAST(datetime_col AS DATE) — SARGable via dynamic seek, with caveats:**
- Casting a datetime column to date is SARGable and can use an index on the datetime column. The mechanism is a dynamic seek. — [TopAnswers (databases)](https://topanswers.xyz/databases?q=297); [SQLServerCentral, "The SQL Server Date Magic: When CAST and CONVERT Keep Your Index Seek"](https://www.sqlservercentral.com/articles/the-sql-server-date-magic-when-cast-and-convert-keep-your-index-seek)
- Brent Ozar: the dynamic CAST seeks a wider range than a hand-written range seek and throws away unneeded rows with a residual predicate. — [Brent Ozar, "How to Think Like the SQL Server Engine: When Statistics Don't Help"](https://www.brentozar.com/?p=277026)
- An SQLServerCentral benchmark found the CAST version used more CPU than the half-open range and gave "a rather off" row estimate. The author would "avoid utilizing these SARGable CASTs unless there's a really good reason". The same thread links the dba.SE question "Cast to date is sargable but is it a good idea?" (dba.stackexchange.com/questions/34047). — [SQLServerCentral forum "Converting a date"](https://www.sqlservercentral.com/forums/topic/converting-a-date-2/page/2)
- Conflicting report: one forum poster saw index scans on 2008 R2, 2012 and 2014 with their CAST test. Another poster replied that the conversion "has been documented and proven many times to be sargable". The outcome depends on query shape and indexing. — [SQLServerCentral, "Why is CAST using an Index Seek??"](https://www.sqlservercentral.com/?p=308301)
- Microsoft Q&A recommends a half-open range (`>= @Start AND < @End`) on the indexed datetime column instead of wrapping the column in functions. — [Microsoft Q&A, best/most efficient datetime filtering](https://learn.microsoft.com/en-sg/answers/questions/5820404/best-most-efficient-datetime-filtering)

**Hidden and implicit conversions: dynamic seeks and their costs (Paul White):**
- Implicit conversions can still produce a seek. The internal functions `GetRangeThroughConvert` and `GetRangeWithMismatchedTypes` compute the seek range at run time through extra Constant Scan, Compute Scalar and Nested Loops operators. These operators carry zero estimated cost because they are added after optimization. — [Paul White, "Dynamic Seeks and Hidden Implicit Conversions" (sql.kiwi, Jan 2012)](https://www.sql.kiwi/2012/01/dynamic-seeks-and-hidden-implicit-conversions.html)
- White: "these hidden implicit conversions can result in inaccurate cardinality and distribution estimates"; "So, even if you get a seek, the plan might be way off overall"; and the engine's extra work means "you are less likely to see an Index Scan when you have done something daft with data types." — [same](https://www.sql.kiwi/2012/01/dynamic-seeks-and-hidden-implicit-conversions.html)
- White: "SQL Server determines a covering range, which depends on the collation." — [same](https://www.sql.kiwi/2012/01/dynamic-seeks-and-hidden-implicit-conversions.html)

**VARCHAR column vs NVARCHAR literal/parameter — collation decides the outcome:**
- Kehayias (2013): under a SQL collation (SQL_Latin1_General_CP1_CI_AS), converting a char/varchar column to nchar/nvarchar causes an index scan. Under a Windows collation (Latin1_General_CI_AS), an index seek is still used. — [Kehayias, "Implicit Conversions that cause Index Scans"](https://www.sqlskills.com/blogs/jonathan/implicit-conversions-that-cause-index-scans/)
- Kehayias, in a comment reply: "If the column is varchar and the parameter is nvarchar it requires a column conversion up to unicode." In the reverse case (NVARCHAR column, VARCHAR parameter), "the parameter side get's converted up to unicode, so it doesn't cause a scan." The only fixes are to match parameter types to column types, or change the column types. — [same](https://www.sqlskills.com/blogs/jonathan/implicit-conversions-that-cause-index-scans/)
- Solomon Rutzky: "it's not the implicit conversion itself that's the issue. The real issue is the change in sort order resulting from that specific conversion scenario: indexed VARCHAR column using a SQL Server collation. The implicit conversion when using the Windows collation had only minimal impact." He also notes that the default collation for new US installations is the SQL collation SQL_Latin1_General_CP1_CI_AS, which is likely why the general "don't mix VARCHAR and NVARCHAR" rule exists. — [Solomon Rutzky, "Impact on Indexes When Mixing VARCHAR and NVARCHAR Types" (2017)](https://sqlquantumleap.com/2017/07/10/impact-on-indexes-when-mixing-varchar-and-nvarchar-types/)
- More discussion: [SQLServerCentral, "varchar, nvarchar and sargability"](https://www.sqlservercentral.com/blogs/varchar-nvarchar-and-sargability); [Microsoft archived blog, "Implicit conversions — ouch"](https://learn.microsoft.com/en-us/archive/blogs/dataplatform/implicit-conversions-ouch); [MSSQLTips 7732](https://mssqltips.com/sqlservertip/7732/implicit-conversions-in-sql-affect-query-performance)

**ISNULL(col, default) > @d in WHERE:**
- An ISNULL wrapper on a column makes the predicate non-SARGable, and the result is typically a scan. Example: `ISNULL(Age, 0) > 18` scans instead of seeking. — [Brent Ozar](https://www.brentozar.com/?p=110468); [SQLServerCentral, "isnull around the predicate and sargability"](https://www.sqlservercentral.com/blogs/isnull-around-the-predicate-and-sargability)
- Darling's demo: on a table with one NULL row and ten non-NULL rows, the ISNULL version still "ha[s] to scan 10 other rows. Just in case." As of the 2021 post (updated 2026) he says the optimizer is not "smart enough to figure out simple use of ISNULL". — [Erik Darling](https://erikdarling.com/things-sql-server-vnext-should-address-isnull-sargability/)
- Exception: on a NOT NULL column, ISNULL's special non-ANSI handling lets a seek happen (Darling's FORCESEEK riddle). — [Erik Darling, "A SARGability Riddle"](https://erikdarling.com/a-sargability-riddle/)

**COUNT(*) > 0 instead of EXISTS:**
- Microsoft's Ward Pond (archived MS blog): in SQL Server 2000, `IF (SELECT COUNT(1)..) > 0` "will process an entire table or index", but from SQL Server 2005 on the COUNT syntax "is now 'converted' to an EXISTS test by the optimizer, and behaves as such." — [Microsoft archived blog, "IF EXISTS (SELECT..) vs. IF (SELECT COUNT(1)..) > 0"](https://learn.microsoft.com/en-us/archive/blogs/wardpond/if-exists-select-vs-if-select-count1-0)
- Redgate/Phil Factor tests found identical I/O and plans on 2005, 2008, 2008 R2, 2012 and 2014. Caveat: "as complexity increases in a query, the optimizer may not always be able to work its magic." — [Redgate, "Finding Correlated Rows Using EXISTS or COUNT"](https://www.red-gate.com/hub/product-learning/sql-prompt/finding-correlated-rows-using-exists-or-count/); [SQLServerCentral copy](https://sqlservercentral.com/articles/finding-correlated-rows-using-exists-or-count)
- Itzik Ben-Gan has a related column on existence tests. — [ITPro Today, "DATA TALES #10: It's a Matter of Existence"](https://itprotoday.com/archived-assets/data-tales-10-it-s-a-matter-of-existence) (not fetched)
- jOOQ treats `(SELECT COUNT(*) …) > 0` → EXISTS as a standard SQL rewrite because "weaker optimisers" may not do it. — [jOOQ manual](https://www.jooq.org/doc/3.18/manual/sql-building/queryparts/sql-transformation/transform-patterns/transform-patterns-scalar-subquery-count-asterisk-gt-zero)
- Note: Ward Pond's evidence is about the `IF (SELECT COUNT…) > 0` form. The student's form is `UPDATE … WHERE (SELECT COUNT(*) … correlated) > 0`, which the Redgate "correlated rows" article covers more directly.

**Old-style comma inner joins:**
- For inner joins, comma syntax and ANSI syntax give the same results and "identical execution plans". Choosing ANSI syntax does not change "the query plan used by SQL Server". The risk is readability, plus the old `*=` outer-join syntax, which was deprecated from SQL Server 2005 and fails at compatibility level 100+. — [Phil Factor, Redgate ST001 article](https://www.red-gate.com/de/hub/product-learning/hub/finding-code-smells-using-sql-prompt-old-style-join-syntax-st001/)
- Bertrand: old-style outer joins can give incorrect results depending on the order in which filter criteria are evaluated. — [Bad Habits: Old-style JOINs](https://letscooking.netlify.app/host-https-sqlblog.org/2009/10/08/bad-habits-to-kick-using-old-style-joins)

**DISTINCT on already-unique rows:**
- "If the Query Optimizer can determine at compile time that there will be no possibility of duplicate rows in the result set (for example, each row contains the table's primary key), the strategies for removing duplicate rows are skipped altogether." — [Microsoft SQL Server 2012 Unleashed, "Queries with DISTINCT" (O'Reilly)](https://www.oreilly.com/library/view/microsoft-sql-server/9780133408539/ch31lev2sec20.html)
- Brent Ozar: with a unique index on a column, the optimizer knows that column "won't produce multiples of a value". — [Brent Ozar, "How Much Can One Column Change a Query Plan? Part 2"](https://www.brentozar.com/archive/2017/09/how-much-can-one-column-change-a-query-plan-part-2/)
- The optimizer also drops a redundant DISTINCT in UNION cases. — [Redgate Simple Talk, "DISTINCT and UNION"](https://www.red-gate.com/simple-talk/databases/sql-server/t-sql-programming-sql-server/distinct-and-union-what-happens-when-you-use-them-together/)
- Contrast: MariaDB does not remove a redundant DISTINCT in a derived table even on a primary key, so this is engine-specific. — [MariaDB MDEV-40435](https://jira.mariadb.org/browse/MDEV-40435)

**SELECT * INTO:**
- Redgate's rule PE003 says SELECT INTO "would lock out all other users" before SQL Server 2005, so the concern today is mostly readability and explicit schema definition. Redgate says SELECT INTO is still useful for temporary tables. — [Redgate Code Analysis performance rules](https://documentation.red-gate.com/codeanalysis/code-analysis-for-sql-server/performance-rules)
- Paul White recommends SELECT INTO as a way to check the data types an expression produces, which shows it is a normal tool. — [sql.kiwi](https://www.sql.kiwi/2012/01/dynamic-seeks-and-hidden-implicit-conversions.html)

### Inferences
- **Clear, measurable cost in SQL Server 2019/2022:**
  - YEAR(START) >= 2016 and DATEDIFF(DAY, col, @x) BETWEEN …: functions on the column with no dynamic-seek path.
  - ISNULL(STOP, '9999-12-31') > @d on a nullable column.
  - RTRIM(col) = N'…': a function on the column, and also an NVARCHAR literal against a VARCHAR column.
  - VARCHAR column vs NVARCHAR literal under the default US SQL collation.
- **Moderate or hidden cost:**
  - CAST(datetime AS DATE): it still seeks, but reads a wider range and gets worse estimates.
  - Implicit conversions under a Windows collation.
- **Mostly cosmetic:** COUNT(*) > 0 vs EXISTS (in simple shapes), comma inner joins, redundant DISTINCT on a key, and SELECT INTO. A realistic student benchmark may show little or no difference for these.
- **The student's "label 0 then UPDATE" two-pass design** probably costs more because it writes every row twice (insert, then update) than because of COUNT vs EXISTS. No source tested this exact shape.
- **GUID stored as NVARCHAR(36), compared with a UNIQUEIDENTIFIER column:** under Microsoft's data-type precedence rules, uniqueidentifier ranks above nvarchar. So the NVARCHAR side would be converted, and if that side is the indexed column being searched, a scan is expected. I did not fetch the precedence page in this session (learn.microsoft.com/sql/t-sql/data-types/data-type-precedence-transact-sql), so verify before citing. Kehayias's 2013 figures cover type pairs only as images, which I could not read.

### Gaps
- **TOP 1 … ORDER BY DESC vs MAX():** I found no source confirming identical plans in SQL Server. Practitioners commonly observe that with a supporting index both become a backward seek plus Top/Stream Aggregate, but this needs the student's own test or a citation.
- **Correlated scalar subqueries in the SELECT list (4 per row):** I found no source on how SQL Server 2019/2022 handles them. They are usually decorrelated into outer joins or apply operators; if decorrelation fails, they run as nested-loop lookups per row. Not verified.
- **RTRIM(col) = N'…':** I found no source covering the specific point that SQL Server ignores trailing spaces in `=` comparisons, which would make RTRIM redundant. Commonly stated, but not verified here.
- **DATEDIFF on a column:** I did not fetch Aaron Bertrand's sqlperformance.com "Performance Surprises and Assumptions: DATEADD" post (https://sqlperformance.com/2016/04/sql-performance/surprises-dateadd), which covers DATEADD/DATEDIFF on columns vs variables.
- I could not open the dba.SE thread "Cast to date is sargable but is it a good idea?" (dba.stackexchange.com/questions/34047), which has answers by Martin Smith and Paul White, to quote its accepted answer.

## Which patterns are flagged by static analyzers (SSDT, SQL Prompt, SonarQube, others)?

### Takeaway
Linters flag the patterns that are cheap to detect from text: COUNT vs EXISTS (Redgate PE013), SELECT INTO (PE003), comma joins (ST001), SELECT * (BP005), TOP without ORDER BY (BP006), and column expressions or functions in WHERE (SSDT SR0006 and SR0015). Neither SQL Prompt's rule list nor SSDT's rule list contains a rule for implicit conversion, redundant DISTINCT, correlated scalar subqueries or TOP-vs-MAX. Those require type or plan information, so plan-cache tools find them instead.

### Cited Findings
- **Redgate SQL Prompt / SQL Code Guard performance rules:**
  - **PE003** "Creation of table by SELECT INTO statement"
  - **PE013** "COUNT used instead of EXISTS". The rule text: EXISTS stops at the first match and is clearer.
  - **PE019** "Consider using EXISTS instead of IN". It admits that "In practice, the optimizer often treats them the same".
  - **PE017** "Incorrect usage of const UDF"
  - The performance list has no rule for non-SARGable predicates, implicit conversion, ISNULL or DISTINCT.
  - Source: [Redgate Code Analysis, Performance rules](https://documentation.red-gate.com/codeanalysis/code-analysis-for-sql-server/performance-rules)
- **Redgate best-practice rules:**
  - **BP005** "Asterisk in select list"
  - **BP006** "TOP without ORDER BY"
  - **BP008** "CAST/CONVERT to var types without length"
  - **BP011** "NULL comparison or addition/substring"
  - No rule for implicit conversion, comma joins or DISTINCT in the BP set.
  - Source: [Redgate Code Analysis, Best practice rules](https://documentation.red-gate.com/codeanalysis/code-analysis-for-sql-server/best-practice-rules)
- **Redgate style rule ST001** "Old-style join is used (...from table1,table2...)". — [Redgate Code Analysis, Style rules](https://documentation.red-gate.com/codeanalysis/code-analysis-for-sql-server/style-rules); [Phil Factor ST001 article](https://www.red-gate.com/de/hub/product-learning/hub/finding-code-smells-using-sql-prompt-old-style-join-syntax-st001/)
- SQL Prompt 9 launched with "over 60" code-analysis rules. — [Redgate, "Avoid T-SQL technical debt using SQL Prompt code analysis"](https://www.red-gate.com/hub/product-learning/sql-prompt/avoid-t-sql-technical-debt-using-sql-prompt-code-analysis)
- **Microsoft SSDT / SQL Database Projects code-analysis rules:**
  - **SR0006** "Move a column reference to one side of a comparison operator to use a column index"
  - **SR0007** "Use ISNULL(column, default_value) on nullable columns in expressions". This one recommends ISNULL, which is the opposite of the SARGability advice. Microsoft's sample project file shows SR0006 and SR0007 being disabled.
  - **SR0015** "Extract deterministic function calls from WHERE predicates"
  - Sources: [Microsoft Learn, SQL code analysis](https://learn.microsoft.com/en-us/sql/tools/sql-database-projects/concepts/sql-code-analysis/sql-code-analysis); rule list mirrored at [GitHub eddings/TSqlRules](https://github.com/eddings/TSqlRules)
- **Community rule sets:**
  - ErikEJ's SqlServer.Rules extends the SSDT analyzers with many more rules. — [SqlServer.Rules docs](https://glama.ai/mcp/servers/@ErikEJ/SqlServer.Rules/blob/c77b51f005f5b51eb819d40a0af50c5ba54aa67f/docs/readme.md)
  - Emergent Software's SQL Server Development Assessment lists "Using a Non-SARGable Expression in a WHERE Clause" as a potential finding. — [SQL Code Conventions](https://emergentsoftware.github.io/SQL-Server-Development-Assessment/best-practices-and-potential-findings/sql-code-conventions)
  - Contrast Security's T-SQL scan rules include "UseAnsiJoin" (against comma joins). — [Contrast, Transact-SQL scan rules](https://docs.contrastsecurity.com/en/transact-sql-scan-rules.html)
- **SonarQube T-SQL:** I could not retrieve the current SonarSource T-SQL rule pages. A SonarSource community thread proposed an EXISTS/NOT EXISTS rule (RSPEC-4801) for T-SQL and PL/SQL, but it does not confirm the rule shipped. — [SonarSource community](https://community.sonarsource.com/t/t-sql-plugin-rule-for-exists-not-exists/1949)

### Inferences
- **Patterns linted by several vendors** are seen across the industry as common enough to warrant a rule: COUNT vs EXISTS, comma joins, SELECT INTO, SELECT *, and functions or expressions on columns in WHERE.
- **The patterns that cost the most** (implicit conversions from type mismatches, non-SARGable ISNULL/YEAR wrappers) are only partly covered by text linters. They are mainly caught at run time by plan-cache tools such as sp_BlitzCache, ConstantCare and Kehayias's script. Those tools are also where the only measured frequency data comes from (ConstantCare: 1,057 and 387 servers).
- **The rules that flag COUNT vs EXISTS and comma joins** themselves admit that the optimizer often gives the same plan (PE019 text; ST001 article). So "flagged by a linter" does not mean "a measurable performance cost in SQL Server 2019/2022".

### Gaps
- I found no published hit-rate data for any linter rule.
- I could not confirm the SonarQube T-SQL rule IDs for these patterns.
- I did not check whether SQLFluff (tsql dialect) or TSQLLint have rules for comma joins, SELECT * or functions on columns.
