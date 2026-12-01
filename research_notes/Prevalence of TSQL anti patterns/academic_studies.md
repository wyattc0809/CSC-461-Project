# Empirical Academic Studies on the Prevalence of SQL Anti-Patterns / SQL Code Smells

Scope note: These notes cover peer-reviewed or academic empirical studies (plus one master's thesis) that count how often SQL anti-patterns occur in real code, bug trackers, Q&A snippets, query logs, or student work. They are mapped to the 10 T-SQL patterns in the student project: (1) SELECT *; (2) non-SARGable predicates / functions on indexed columns; (3) GUIDs stored as NVARCHAR(36) causing implicit conversion; (4) cursors / WHILE loops doing row-by-row INSERTs with a commit per row; (5) correlated scalar subqueries per row, TOP 1 ... ORDER BY instead of MAX(); (6) non-inlineable scalar UDFs per row; (7) ISNULL(col, sentinel) in predicates; (8) insert-then-UPDATE with COUNT(*) > 0 instead of EXISTS; (9) old-style comma joins; (10) unnecessary DISTINCT.

Numbers below were taken from the primary papers (full text read via arXiv/ar5iv HTML or PDF text extraction) unless marked "(secondary)".

---

## Q1. What did SQLCheck (Dintyala, Narechania, Arulraj, SIGMOD 2020) find, and which of the 10 patterns does its taxonomy include?

### Takeaway
SQLCheck is the largest count of SQL anti-patterns in open-source code. Across ~174K SQL statements from 1,406 GitHub repos, the two most frequent anti-patterns were **Implicit Columns (26,488 detections)** and **Column Wildcard Usage, i.e. SELECT * (12,313)**. Together they make up well over half of all 63,058 detections. Of the 10 project patterns, its 26-type taxonomy covers only SELECT *, a DISTINCT-related pattern ("DISTINCT and JOIN", 4 hits), and loosely index/data-type issues. It has no category for non-SARGable functions, cursors, correlated subqueries, scalar UDFs, comma joins or COUNT vs EXISTS.

### Cited Findings
- Citation: Prashanth Dintyala, Arpit Narechania, Joy Arulraj, "SQLCheck: Automated Detection and Diagnosis of SQL Anti-Patterns," SIGMOD 2020, DOI 10.1145/3318464.3389754; arXiv:2004.10232 (Apr 2020). — [arXiv](https://arxiv.org/abs/2004.10232); [ar5iv HTML](https://ar5iv.labs.arxiv.org/html/2004.10232); [CMU course copy](https://15799.courses.cs.cmu.edu/spring2022/papers/16-rewriting/dintyala-sigmod2020.pdf)
- Evaluation populations:
  - **1,406 open-source GitHub repositories**, from which **~174 thousand embedded SQL statements** were extracted.
  - A user study in which **23 students wrote 987 SQL statements** for a bike e-commerce app.
  - **15 Django web applications**.
  - **31 Kaggle SQLite databases**.
  - — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
- Taxonomy (Table 1): 26 anti-patterns (APs) in 4 categories. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
  - **Logical design:** Multi-Valued Attribute, No Primary Key, No Foreign Key, Generic Primary Key, Data In Metadata, Adjacency List, God Table.
  - **Physical design:** Rounding Errors, Enumerated Types, External Data Storage, Index Overuse, Index Underuse, Clone Table.
  - **Query:** Column Wildcard Usage, Concatenate Nulls, Ordering by RAND, Pattern Matching, Implicit Columns, DISTINCT and JOIN, Too Many Joins.
  - **Data:** Missing Timezone, Incorrect Data Type, Denormalized Table, Information Duplication, Redundant Column, No Domain Constraint.
- Headline totals on the GitHub corpus: — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
  - The older tool **dbdeo detected 14,764 APs** (11 types).
  - **SQLCheck detected 63,058 APs** (21 types) with inter-query analysis, or **86,656** (18 types) with intra-query analysis only.
  - The paper says SQLCheck found 2.6x more APs than dbdeo.
- Per-AP counts on GitHub (Table 3, SQLCheck column). The parenthesised value is the user-study count. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
  - **Implicit Columns 26,488** (user study 24)
  - **Column Wildcard Usage (SELECT \*) 12,313** (user study 54, the highest count in the user study)
  - No Primary Key 6,875 (70)
  - Generic Primary Key 5,123
  - God Table 3,371
  - Multi-Valued Attribute 1,503
  - Rounding Errors 1,426
  - No Foreign Key 1,389
  - Data in Metadata 1,352
  - Pattern Matching 1,065
  - Clone Table 516
  - **Index Underuse 506**
  - Enumerated Types 462
  - Readable Password 295
  - Index Overuse 228
  - Adjacency List 93
  - **Concatenate Nulls 63**
  - External Data Storage 63
  - Ordering by RAND 27
  - **DISTINCT and JOIN 4**
  - **Too Many Joins 4**
- Kaggle databases (data analysis): **Incorrect Data Type = 28** of 200 total APs across 31 databases. No Primary Key = 68. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
- Django apps: 123 APs detected across the apps; the authors reported 32 of them to developers. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
- Precision on a manually checked subset (Table 2): SQLCheck had 1,588 true positives and 358 false positives, versus 93 TP and 3,783 FP for dbdeo. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
- Internal inconsistencies to be aware of: — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
  - "Readable Password" appears in Table 3 but not in the Table 1 taxonomy.
  - There are two different GitHub totals (63,058 vs 86,656).
  - The paper reports raw detection counts, **not the percent of repos affected**.

### Inferences
- SELECT * (pattern 1) is the best-documented and most frequent query-level anti-patterns in open-source SQL. In SQLCheck it outnumbers every logical/physical design smell except when combined with "Implicit Columns".
  - Implicit Columns, in Karwin's terminology, covers both `SELECT *` and `INSERT` without a column list.
- Dividing 12,313 SELECT * detections by ~174K statements gives a crude ~7% of statements. Adding Implicit Columns raises that to roughly 22%. This is the note-writer's arithmetic, not a figure the paper reports. Statement counts and detection counts may not be 1:1.
- The near-zero count for "DISTINCT and JOIN" (4) reflects the narrowness of that rule, not a measure of how often DISTINCT is unnecessary.
- "Index Underuse" (506) is the closest proxy for missing or unused indexes. It does not detect functions wrapped around indexed columns.

### Gaps
- SQLCheck does not report percent-of-repositories figures, so "X% of projects use SELECT *" cannot be derived from it.
- No SQLCheck rule targets these project patterns, so the paper gives no frequency for them:
  - non-SARGable predicates (YEAR(col), CONVERT(col), DATEDIFF on columns)
  - GUID-as-string implicit conversion
  - cursors / WHILE loops
  - correlated scalar subqueries
  - scalar UDFs
  - comma joins
  - ISNULL in predicates
  - COUNT(*) > 0 vs EXISTS
- The final ~7.5K characters of the ar5iv page (mostly references/appendix) were not read.

---

## Q2. What did Muse, Rahman, Nagy, Cleve, Khomh, Antoniol (MSR 2020) report?

### Takeaway
In 150 open-source Java data-intensive projects, **Implicit Columns (SELECT \*) was the most prevalent SQL smell, with a median of 1.67% of database-access queries per project**; Business-domain projects had a median of 2.98%. The smell is introduced early and rarely removed: 80.5% of files that had it kept it in every snapshot. Its association with bugs was not statistically significant.

### Cited Findings
- Citation: Biruk Asmare Muse, Mohammad Masudur Rahman, Csaba Nagy, Anthony Cleve, Foutse Khomh, Giuliano Antoniol, "On the Prevalence, Impact, and Evolution of SQL Code Smells in Data-Intensive Systems," MSR 2020 (Seoul); arXiv:2201.02215 (posted Jan 2022). — [arXiv](https://arxiv.org/abs/2201.02215); [ar5iv HTML](https://ar5iv.arxiv.org/html/2201.02215); [MSR 2020 page](https://2020.msrconf.org/details/msr-2020-papers/28/On-the-Prevalence-Impact-and-Evolution-of-SQL-code-smells-in-Data-Intensive-Systems); [Polytechnique Montréal record](https://publications.polymtl.ca/9344/)
- Population: — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
  - **150 open-source Java projects** from GitHub, each with ≥10 database-access queries.
  - Per-project averages: 146 KLOC, 121 SQL queries and 15 data-access classes.
  - Domains: Library 97, Business 23, Utility 19, Multimedia 11.
  - Access APIs: Android SQLite API, JDBC, JPA, Hibernate.
  - Data volume: 1,648 versions and 139,017 source files analysed.
- Tool: SQLInspect (Nagy & Cleve), which detected 4 SQL smells taken from Karwin's catalog: **Implicit Columns, Fear of the Unknown (NULL misuse), Ambiguous Groups, Random Selection**. — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
- Prevalence is defined as smells ÷ database-access queries. — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
  - **Implicit Columns** had a median prevalence of **1.67%** across all projects (about 2 per 100 queries), the most frequent smell.
  - **Fear of the Unknown** had a median of **0.8%** overall, and a median of zero within every domain.
  - **Ambiguous Groups** and **Random Selection** were absent in the latest versions.
- Implicit Columns by domain (Table 3): — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)

  | Domain | Median | Mean |
  |---|---|---|
  | Business | 2.98% | 8.49% |
  | Utility | 1.68% | 5.27% |
  | Library | 0.75% | 7.93% |
  | Multimedia | 0.23% | 5.47% |

  - The mean is much higher than the median, which indicates a skewed distribution with heavy outliers.
  - Example outliers: Tablesaw had 31 of 45 queries smelly; calcite-elasticsearch had 79 of 167.
- Manual validation: of 98 Implicit Columns instances in 10 random projects, **≥70% retrieved three or more unused columns, and 15% retrieved nine or more**. — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
- Evolution: — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
  - **89.5% of files with Implicit Columns** (72.5% for Fear of the Unknown) had the smell from the first snapshot.
  - **80.5% of Implicit-Columns files** (65% for Fear of the Unknown) kept it in all snapshots, i.e. it was never fixed.
  - For comparison, 65% of LongMethod files kept that traditional smell in all snapshots.
- Bug association: — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
  - 21,973 file revisions were analysed, 3,215 of them bug-inducing.
  - Implicit Columns: p = 0.2377, Cramér's V = 0.0069. Not significant.
  - Fear of the Unknown: p = 0.1671. Not significant.
  - Traditional smells such as ComplexClass were significant (p < 0.001).
- Related secondary claim: reviews describe de Almeida Filho et al. (2019) as studying SQL anti-patterns in **PL/SQL** projects on GitHub. One summary says "implicit columns" was the most common anti-pattern there as well. **(secondary)** — [search-result summaries citing Muse et al.](https://ar5iv.arxiv.org/html/2201.02215)

### Inferences
- In application-embedded SQL (Java), SELECT * appears in a minority of queries: a median of about 1.7% per project. However, it is present in most projects that have any SQL, and it persists for years once introduced. Expect SELECT * in production code, but not in most individual queries.
- "Fear of the Unknown" (mishandling NULL) is the closest smell to pattern 7, ISNULL(col, sentinel) in predicates. The two are not the same thing. It was the second most common smell, but rare: a median of 0 within each domain.
- Implicit Columns has a weak, non-significant link to bugs. This supports the view that SELECT * is mainly a performance/maintainability problem, not a correctness one.

### Gaps
- Muse et al. report per-query medians, not the percent of projects containing at least one smell.
- SQLInspect detects only 4 smells, so this paper says nothing about patterns 2–6 or 8–10.
- I could not retrieve de Almeida Filho et al. (2019, PL/SQL) or Nagy et al.'s PL/SQL study directly, so their numbers are unverified. PL/SQL is the closest analogue to T-SQL stored procedures, so this is the most relevant missing source.

---

## Q3. Other studies: ORM/web-app performance anti-patterns, student/novice errors, Stack Overflow snippets, query logs

### Takeaway
- **Bug-tracker studies of web apps** (Yang et al. ICSE 2018; Shao et al. ICSME 2020) find these frequencies:
  - **Missing indexes** is the single most common root cause of database-access performance bugs (24/140 and 30/204).
  - **N+1 / row-at-a-time query loops** are very common in ORM apps (27 of 140 Rails bugs).
  - **Unnecessary column retrieval** (the SELECT * family) is a small share of bugs.
  - **"Existing index not leveraged"**, including a type-mismatch implicit-conversion case, was a newly identified anti-pattern in 9 of 140 bugs.
- A **Stack Overflow / open-source static analysis** (Ion, TU Delft thesis 2021) found **19.17% of 191,994 queries** had at least one semantic smell.
- **Student-query studies** (Taipalus et al.; Brass & Goldberg) show "complications", i.e. unnecessarily complex but correct SQL such as unnecessary joins or DISTINCT, appear in **5%–46% of final answers per exercise**.

### Cited Findings

**Yang, Subramaniam, Lu, Yan, Cheung, "How not to structure your database-backed web applications: a study of performance bugs in the wild," ICSE 2018, DOI 10.1145/3180155.3180194** — [PDF (NSF PAR)](https://par.nsf.gov/servlets/purl/10067547)
- Population: — [PDF](https://par.nsf.gov/servlets/purl/10067547)
  - 12 popular open-source **Ruby on Rails (ActiveRecord ORM)** applications.
  - 140 performance issues sampled from their bug trackers.
  - 64 issues found by profiling 40 problematic actions.
  - Combined total: 204 issues, which yielded 9 ORM performance anti-patterns.
- Table 6 counts per cause (64 profiled + 140 bug-tracker): — [PDF](https://par.nsf.gov/servlets/purl/10067547)
  - Inefficient Computation: 8 + 18
  - Unnecessary Computation: 5 + 17
  - **Inefficient Data Accessing (includes N+1 / loop queries): 15 + 29**
  - **Unnecessary Data Retrieval: 1 + 8**
  - Inefficient Rendering: present
  - Missing Fields: 3 + 5
  - **Missing Indexes: 3 + 30**
  - Content-Display Trade-offs: 22 + 14
  - Functionality Trade-offs: 2 + 19
  - "About half of the performance issues that we studied suffer from API misuses."
- Their static checker scanned the latest versions of the 12 apps and found **428 instances of 9 simple API-misuse patterns**. All 428 were confirmed; 53 were confirmed by developers and 29 fixed. — [PDF](https://par.nsf.gov/servlets/purl/10067547)
  - **`any?`, which issues a COUNT query, used instead of `exists?`: 42 instances, in 9 of 12 apps.** This is the ORM-level analogue of pattern 8, COUNT(*) > 0 vs EXISTS.
  - `.map` instead of `.pluck`, i.e. loading full rows rather than needed columns: 31.
  - `.count` vs `.size`: 42.
  - `where.first` vs `find_by`: 287.
  - **`each.update` instead of `update_all` (row-by-row updates): 7.**
- Fixing the 64 profiled issues gave an average **~6x** server-time improvement (3.57 s down to 0.49 s), with a maximum of ~39x. **>78% of fixes needed fewer than 5 lines** of code. — [PDF](https://par.nsf.gov/servlets/purl/10067547)

**Shao, Qiu, Yu, Yang, Jin, Xie, Wu, "Database-Access Performance Antipatterns in Database-Backed Web Applications," ICSME 2020, DOI 10.1109/ICSME46990.2020.00016** — [PDF (NSF PAR)](https://par.nsf.gov/servlets/purl/10277614)
- Population: — [PDF](https://par.nsf.gov/servlets/purl/10277614)
  - **140 database-access performance bugs** from 7 "direct-accessing", non-ORM web applications: BugZilla, **DNN (C#/.NET)**, Joomla!, MediaWiki, WordPress, Moodle, Odoo.
  - Languages: PHP, C#, Python, Perl.
  - Starting catalog: 24 known anti-patterns from a literature survey.
- 107 of the 140 bugs matched known anti-patterns. Counts per anti-pattern (this study / Yang et al.): — [PDF](https://par.nsf.gov/servlets/purl/10277614)
  - **AP-19 Missing indexes: 24 / 30**, "the highest in both studies". The DNN (C#) app alone had 13.
  - AP-10 Not merging selection predicates: 16 / 0.
  - AP-08 Not caching: 10 / 0.
  - AP-01 Inefficient queries: 9 / 12.
  - AP-15 Unnecessary row retrieval: 9 / 1.
  - AP-16 Unnecessary whole queries: 9 / 3.
  - **AP-14 Unnecessary column retrieval: 4 / 4.**
  - **AP-13 Inefficient updating ("unbatched writes", N separate UPDATEs): 3 / 1.**
  - **AP-09 Inefficient lazy loading (N+1): 0 / 27.**
  - AP-04 Loop-invariant queries: 1 / 5.
  - AP-23 Unbounded queries: 3 / 14.
- 33 bugs did not match known anti-patterns and gave **10 new anti-patterns** (Table IV). — [PDF](https://par.nsf.gov/servlets/purl/10277614)
  - **AP-25 Existing indexes not leveraged: 9 bugs.** Example: Joomla! #29845 joined a varchar `id` column to an integer column. "it has to do an extra type conversion … After casting, the index cannot be leveraged". The fix changed the column type from varchar to INT. This is a direct analogue of pattern 3.
  - **AP-27 Changing subqueries to join operations: 6.**
  - AP-28 Changing joins to subqueries: 5.
  - AP-29 Joining unused tables: 4.
  - AP-26 Non-optimal force index: 3.
  - AP-30 Unnecessary locks: 2.
  - **AP-31 Subquery returning duplicated rows (fixed by *adding* DISTINCT): 1.**
  - AP-32, AP-33, AP-34: 1 each.
- Literature context reported by Shao: Lyu et al. surveyed 56 papers and 1 book and reported 8 performance and 3 security anti-patterns. Chen et al. surveyed 5 papers and reported 17. — [PDF](https://par.nsf.gov/servlets/purl/10277614)

**Lyu, Gui, Wan, Halfond, "An Empirical Study of Local Database Usage in Android Applications," ICSME 2017, DOI 10.1109/ICSME.2017.75** **(secondary)**
- Studied SQLite usage in Android apps, including "performance issues related to using database transactions in loops". The secondary source reports that 40.8% of apps use no DBMS and that 93.1% of DB-using apps use SQLite. — [secondary summary, arXiv 2605.06817](https://arxiv.org/pdf/2605.06817)
- Follow-up: Lyu, Li, Halfond, "Remove RATs from Your Code: Automated Optimization of Resource Inefficient Database Writes for Mobile Applications," ISSTA 2018. It detects **database writes inside loops that trigger per-statement autocommit**, which is pattern 4's "commit per row". Fixing them reduced energy/runtime of affected events by **25%–90%**. — [ISSTA 2018 page](https://solar.cs.ucl.ac.uk/appoptimization.github.io/publications/LLH2018)

**Claudiu Ion, "A Static-Based Approach to Detect SQL Semantic Bugs," MSc thesis, TU Delft, 2021** (not peer-reviewed) — [PDF](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
- Datasets: — [PDF](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
  - SQL extracted from **Stack Overflow** posts: 394,477 extracted, 172,232 syntactically valid.
  - The **EvoSQL** dataset of SELECT queries from 3 open-source GitHub projects.
  - The tool applies 25 rules derived mostly from Brass & Goldberg.
- Results: — [PDF](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
  - **36,818 of 191,994 queries (19.17%) had at least one semantic bug/smell.**
  - Most frequent on Stack Overflow: **missing join predicates (median prevalence 5.98%)**, constant output column (3.62%), unnecessary COUNT argument (3.35%). Most other rules were below 0.5%.
  - In EvoSQL, the author attributes a **43.23%** median prevalence of "constant output column" mostly to the implicit-columns (SELECT *) smell, based on manual inspection.
  - Caution: this mapping of SELECT * onto "constant output column" is the thesis author's interpretation.
- Rules relevant to the project patterns include "Unnecessary DISTINCT in aggregations", "Unnecessary GROUP BY clause (replaceable by SELECT DISTINCT)", "Unnecessary JOIN", "Comparison with NULL", and "Unnecessary SELECT list in EXISTS". Except for the top three bugs above, these were each below about 0.5% median prevalence. — [PDF](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)

**Brass & Goldberg, "Semantic Errors in SQL Queries: A Quite Complete List," QSIC 2004; extended in Journal of Systems and Software 79 (2006) 630–644** — [author preprint](https://users.informatik.uni-halle.de/~brass/sem04/semerr1.pdf); [dblp](https://dblp.uni-trier.de/rec/conf/qsic/BrassG04.html)
- Catalog of 43 semantic errors, including a section on "Unnecessary Complications". A later paper (Qr-Hint) notes that many of the 43 are "efficiency and stylistic errors" rather than logic errors. — [Qr-Hint, arXiv 2404.04352](https://arxiv.org/pdf/2404.04352)
- Empirical anecdote: in one exam exercise, **10 of 70 students** wrote an inconsistent (always-false) condition. **(from search snippet of preprint)** — [preprint](https://users.informatik.uni-halle.de/~brass/sem04/semerr1.pdf)
- Goldberg's student-exam data reportedly gave **3.6%** prevalence for "constant output column" (as cited by Ion 2021). — [Ion thesis](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)

**Taipalus & Perälä, "What to Expect and What to Focus on in SQL Query Teaching," SIGCSE 2019, DOI 10.1145/3287324.3287359** — [accepted version (JYX)](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
- Population: 744 students in 3 cohorts, with >123,000 queries collected. **8,773 final answers** were analysed, of which 2,765 were incorrect. — [JYX](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
- Error framework: 105 errors and complications, including 38 syntax errors and **24 "complications"**. Complications are "e.g., unnecessary joins and other structural problems which could be formulated in a simpler fashion". — [JYX](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
- **Complications occurred in 0.05–0.46 of all final answers per exercise.** — [JYX](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
  - Examples: 0.37 in a multi-table exercise; 0.46 in B10; 0.41 in a self-join exercise.
  - Complications were present in every exercise.
  - They were "more persistent than syntax or semantic errors", i.e. students left them uncorrected.
- SEM-4 "duplicate rows" (missing DISTINCT, the opposite of unnecessary DISTINCT) reached 0.20 of incorrect answers in one exercise. — [JYX](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
- Correlated subquery exercises had the lowest success rates. Ahadi et al., as compared in this paper, reported 41% success for correlated and 43% for uncorrelated subqueries. — [JYX](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
- Parent study: Taipalus, Siponen, Vartiainen, "Errors and Complications in SQL Query Formulation," ACM TOCE 2018, DOI 10.1145/3231712. It analysed over 33,000 student queries. **(secondary/search snippet)** — [JYX record](https://jyx.jyu.fi/jyx/Record/jyx_123456789_59322/Description)

**Jain, Moritz, Halperin, Howe, Lazowska, "SQLShare: Results from a Multi-Year SQL-as-a-Service Experiment," SIGMOD 2016, DOI 10.1145/2882903.2882957** — [PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)
- Population: — [PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)
  - **24,275 hand-written queries** from 591 users (mostly scientists).
  - 3,891 tables and 7,958 views.
  - The system ran on **Microsoft SQL Server / Azure SQL**, so the queries are T-SQL.
- Feature usage: — [PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)
  - Sorting in **24%** of queries.
  - Outer joins **11%**.
  - Top-k **2%**.
  - Window functions **~4%**.
  - Mean of 18.12 operators per query, 2.71 distinct operators, 2.31 tables accessed.
- SELECT * by design: every uploaded table is wrapped in a view of the form `SELECT * FROM T`. Users complained about having to list every column when renaming one, and asked for richer column wildcards. — [PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)
- Comparison with SDSS: SDSS queries look "canned rather than hand-written" (most are about 200 characters), whereas SQLShare queries are more complex. — [PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)

**Muse, Nafi, Khomh, Antoniol, "Data-access performance anti-patterns in data-intensive systems," arXiv:2208.08918 (2022)**
- A registered-report plan to mine GitHub issues of 75 NoSQL and 87 polyglot systems. No frequency results are in the preprint. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2208.08918)

### Inferences
- In real application bug trackers, the **index problems** are the dominant measured cause of SQL performance bugs, ahead of SELECT *. That covers missing indexes, and indexes that are present but not used because of type mismatch or query shape. This supports the project's emphasis on non-SARGable predicates (pattern 2) and implicit conversion (pattern 3) as realistic.
  - Caveat: the studies do not separately count "function wrapped around column".
- **Row-at-a-time access** is consistently found:
  - N+1 lazy loading (27/140 Rails bugs)
  - unbatched updates (`each.update`, 7 instances; AP-13)
  - per-row autocommit writes in Android loops (Lyu et al.)
  - These are the application-tier analogue of T-SQL cursor/WHILE row-by-row loops with commit per row (pattern 4).
- **COUNT vs EXISTS (pattern 8)** has a direct measured analogue: `any?` (which generates COUNT) instead of `exists?`, found in 9 of 12 Rails apps.
- Unnecessary DISTINCT (pattern 10) and other "complications" are frequent in novice SQL, at up to 46% of final answers per exercise. Their measured frequency in professional code is low (<0.5% of Stack Overflow queries for related rules; 4 hits in SQLCheck), but the rules used are narrow.

### Gaps
- I could not access these, so no figures are available from them:
  - Sharma et al., "Smelly relations: measuring and understanding database schema quality" (ICSE-SEIP 2018), an open-source and industrial schema-smell study. The Georgia Tech PDF returned 403.
  - The SDSS SkyServer traffic/log reports (Singh et al.).
  - Arzamasova et al.
  - Nagy & Cleve's SQLInspect tool papers.
- I could not get the exact percentages of DISTINCT, nested subqueries or SELECT * in the SQLShare and SDSS logs. The paper reports only the features listed above.
- The ICSME 2017 Lyu et al. figures (share of apps with transactions in loops) were only available second-hand.

---

## Q4. Do any studies report frequency of cursors/loops, correlated subqueries, implicit type conversions, comma joins, unnecessary DISTINCT, or functions on columns in WHERE?

### Takeaway
Direct, quantified prevalence exists only for **SELECT \*** (strong evidence). There is partial or analogue evidence for **row-by-row loops**, **implicit conversion / unused indexes**, **COUNT vs EXISTS**, **unnecessary DISTINCT/complications**, and **NULL handling**. I found **no empirical prevalence study** that counts these in real code:
- T-SQL cursors
- scalar UDFs
- comma (implicit) joins
- TOP 1 ORDER BY vs MAX
- functions/CONVERT/DATEDIFF on indexed columns in WHERE

### Cited Findings (mapped to the 10 project patterns)
1. **SELECT \***: the strongest evidence.
   - 12,313 Column Wildcard + 26,488 Implicit Columns detections in 1,406 GitHub repos. — [SQLCheck](https://ar5iv.labs.arxiv.org/html/2004.10232)
   - Median 1.67% of queries per project in 150 Java projects; 80.5% of affected files never fixed. — [Muse et al.](https://ar5iv.arxiv.org/html/2201.02215)
   - "Unnecessary column retrieval" in 4/140 web-app performance bugs. — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614)
   - `.map` vs `.pluck` misuse found 31 times in 12 Rails apps. — [Yang et al.](https://par.nsf.gov/servlets/purl/10067547)
2. **Non-SARGable predicates / functions on columns**: no direct count found.
   - Closest: "Existing indexes not leveraged", 9/140 bugs. — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614)
   - "Index Underuse", 506 detections. — [SQLCheck](https://ar5iv.labs.arxiv.org/html/2004.10232)
   - "Missing indexes", 24/140 and 30/204 bugs, the most common category. — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614); [Yang et al.](https://par.nsf.gov/servlets/purl/10067547)
3. **Implicit conversion from type mismatch (GUID as NVARCHAR)**:
   - One documented real-world case: Joomla! #29845, a varchar/int join that defeated the index, inside the AP-25 category (9 bugs). — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614)
   - "Incorrect Data Type" found 28 times across 31 Kaggle databases. — [SQLCheck](https://ar5iv.labs.arxiv.org/html/2004.10232)
   - Student data-type-mismatch syntax errors (SYN-3) reached up to 0.32 of incorrect answers in one exercise. That reflects errors, not the performance issue. — [Taipalus & Perälä](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
4. **Cursors / row-by-row loops with commit per row**: no T-SQL cursor counts found. Application-level analogues:
   - N+1 lazy loading, 27 of 140 Rails bugs. — [Shao et al., Table III, Yang column](https://par.nsf.gov/servlets/purl/10277614)
   - `each.update` vs `update_all`, 7 instances. — [Yang et al.](https://par.nsf.gov/servlets/purl/10067547)
   - Inefficient updating (N separate UPDATEs), 3 + 1 bugs. — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614)
   - Android writes in loops with per-statement autocommit, with 25–90% savings once fixed. — [Lyu et al. ISSTA 2018](https://solar.cs.ucl.ac.uk/appoptimization.github.io/publications/LLH2018)
5. **Correlated scalar subqueries / TOP 1 vs MAX**: no prevalence count in production code.
   - "Changing subqueries to join operations" was the fix in 6/140 bugs. — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614)
   - Correlated subqueries are among the hardest concepts for students (about 41% success). — [Taipalus & Perälä](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
6. **Non-inlineable scalar UDFs**: no prevalence study found in this search.
7. **ISNULL(col, sentinel) in predicates**: no direct count.
   - Nearest is "Fear of the Unknown", NULL misuse, at a median of 0.8% of queries. — [Muse et al.](https://ar5iv.arxiv.org/html/2201.02215)
   - "Concatenate Nulls", 63 detections. — [SQLCheck](https://ar5iv.labs.arxiv.org/html/2004.10232)
   - "Comparison with NULL" rule, below about 0.5% on Stack Overflow. — [Ion 2021](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
8. **COUNT(*) > 0 instead of EXISTS / insert-then-update**:
   - `any?` (COUNT query) instead of `exists?`: 42 instances in 9 of 12 Rails apps.
   - `if exists? find else create` instead of `find_or_create_by`: 1 instance.
   - — [Yang et al.](https://par.nsf.gov/servlets/purl/10067547)
9. **Old-style comma joins**: no prevalence count found.
   - The related "missing join predicates" bug, a classic risk of comma joins, was the most frequent semantic bug on Stack Overflow, at a median of 5.98%. — [Ion 2021](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
   - Missing joins (SEM-3) reached up to 0.34 of incorrect student answers in one exercise. — [Taipalus & Perälä](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
10. **Unnecessary DISTINCT**:
    - "DISTINCT and JOIN", 4 detections. — [SQLCheck](https://ar5iv.labs.arxiv.org/html/2004.10232)
    - "Unnecessary DISTINCT in aggregations", below about 0.5% median. — [Ion 2021](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
    - Student "complications" (which include redundant constructs), 5–46% of final answers per exercise. — [Taipalus & Perälä](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download)
    - Counter-example: one real bug was *fixed by adding* DISTINCT (AP-31). — [Shao et al.](https://par.nsf.gov/servlets/purl/10277614)

### Inferences
- Rough likelihood ranking from the measured evidence alone (author's judgment):
  - **Highest:** SELECT *.
  - **High** (index-defeating predicates and type mismatches, under the "missing/unused index" umbrella): non-SARGable predicates (2) and implicit conversion (3).
  - **High in app code, unmeasured in T-SQL:** row-by-row loops (4).
  - **Moderate:** COUNT vs EXISTS (8).
  - **Common among novices, rarely measured in professionals:** unnecessary DISTINCT (10) and missing-join or comma-join risks (9).
  - **No measured data:** scalar UDFs (6), correlated scalar subqueries and TOP 1 vs MAX (5), and ISNULL-wrapped predicates (7).
- For patterns 5, 6, 7 and 9, the case for real-world likelihood must rely on practitioner sources (e.g., Karwin's *SQL Antipatterns*, Microsoft documentation, vendor tooling), not measured prevalence. The report should label these as opinion/experience.

### Gaps
- No academic study found that statically scans **T-SQL stored-procedure corpora** (e.g., GitHub .sql files for SQL Server) for cursors, scalar UDFs, non-SARGable predicates or comma joins.
- Commercial linters (SQL Enlight, SonarQube T-SQL rules) define such rules, and Ion's thesis cites SQL Enlight rule E0102. No published prevalence numbers from them were found.

---

## Q5. Caveats: are these studies mostly MySQL/PostgreSQL/ORM web apps rather than T-SQL stored procedures? How does that affect generalization?

### Takeaway
Yes. Almost all measured-prevalence data come from **application-embedded SQL** (Java/JDBC/JPA/Android SQLite, Ruby on Rails ActiveRecord, PHP/Python/Perl web apps), **open-source GitHub projects**, **Stack Overflow snippets**, or **student exercises**. Only small slices touch SQL Server:
- the DNN C# application in Shao et al.
- the SQLShare workload, which ran on SQL Server/Azure SQL but was written by scientists, not production developers.

Procedural T-SQL constructs therefore have essentially no direct measurement: cursors, WHILE loops, scalar UDFs, and transaction-per-row.

### Cited Findings
- Muse et al.: Java projects only, using the Android SQLite API, JDBC, JPA and Hibernate. — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)
- SQLCheck: open-source GitHub repos (embedded SQL), Django apps, Kaggle SQLite databases, and a student user study. — [ar5iv](https://ar5iv.labs.arxiv.org/html/2004.10232)
- Yang et al.: 12 Ruby on Rails ORM apps. — [PDF](https://par.nsf.gov/servlets/purl/10067547)
- Shao et al.: 7 direct-access apps in PHP, C#, Python and Perl; DNN is the only .NET/SQL Server-oriented one. — [PDF](https://par.nsf.gov/servlets/purl/10277614)
- SQLShare: T-SQL on Microsoft SQL Server/Azure. The workload is ad hoc scientific analysis, and every base table is exposed through `SELECT *` views by design. — [PDF](https://faculty.washington.edu/billhowe/publications/pdfs/jain2016sqlshare.pdf)
- Ion 2021: Stack Overflow snippets (any dialect) plus 3 GitHub projects. — [PDF](https://repository.tudelft.nl/file/File_fd3a5740-17d5-4752-8f4c-ef3c774d1b49)
- Taipalus et al.: university students in a teaching environment. Brass & Goldberg: student exams. — [JYX](https://jyx.jyu.fi/bitstreams/17d30eef-55d2-450e-9de3-fe9fc760742f/download); [preprint](https://users.informatik.uni-halle.de/~brass/sem04/semerr1.pdf)
- Muse et al. note that SQL smell research is thin compared with traditional code smells. They cite only a few prior prevalence studies: de Almeida Filho 2019, Lyu 2019, Sharma 2018. — [ar5iv](https://ar5iv.arxiv.org/html/2201.02215)

### Inferences
- Static detectors such as SQLCheck and SQLInspect mostly analyse single SELECT strings extracted from host code. They cannot see procedural constructs or cross-statement patterns: cursor loops, insert-then-update, commit-per-row, UDF bodies. **Absence of evidence here is not evidence of rarity** in T-SQL shops.
- ORM-generated SQL rarely contains hand-written YEAR(col)-style predicates, comma joins or cursors. ORM-era studies therefore likely *under-represent* patterns 2, 4, 5, 6 and 9 relative to legacy hand-written T-SQL stored procedures. They likely *over-represent* N+1 and lazy-loading issues.
- Open-source projects skew toward MySQL/PostgreSQL/SQLite. Enterprise SQL Server codebases (healthcare, finance) are mostly closed-source, so they are absent from GitHub-mined datasets. This matters for a "patients" scenario.
- Student/novice studies are useful upper bounds for "complications" such as unnecessary DISTINCT and comma joins with missing predicates. They overstate how often experienced developers make these errors.

### Gaps
- No study found that measures anti-pattern prevalence in industrial/closed-source SQL Server codebases or in SQL Server query-store or plan-cache telemetry.
- Microsoft's own published telemetry (e.g., Froid / scalar UDF inlining papers reporting how many customer databases use scalar UDFs) was outside this search's scope. It would be the best source for pattern 6 and should be checked by another researcher.
