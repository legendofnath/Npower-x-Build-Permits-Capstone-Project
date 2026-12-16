# Decisions Log

Record each team decision here and post a link to it in `#decisions`.

Format: date, decision, owner, status (proposed, approved, or changed).

| Date | Decision | Owner | Status |
|---|---|---|---|
| 2026-12-09 | Architecture from README (S3 raw/processed, Glue crawler and job, Athena, QuickSight, IAM and CloudTrail) is the starting point | Team | Proposed |
| 2026-12-09 | Naming and tagging follow the Group 6 conventions in TEAM_PLAN.md | Nathan | Proposed |
| 2026-12-15 | Use Chicago open data as the main dataset, because it records how long each permit took | Nathan | Approved |
| 2026-12-15 | Clean the data with Athena instead of a Glue job, which leaves less to run and maintain | Nathan | Proposed |
| 2026-12-16 | Do not present Anaheim findings until the export is complete; the first file stopped at 2,000 rows | Nathan | Proposed |
