# Decisions Log

Record each team decision here and post a link to it in `#decisions`.

Format: date, decision, owner, status (proposed, approved, or changed).

| Date | Decision | Owner | Status |
|---|---|---|---|
| 2026-12-09 | Architecture from README (S3 raw/processed, Glue crawler and job, Athena, QuickSight, IAM and CloudTrail) is the starting point | Team | Proposed |
| 2026-12-09 | Naming and tagging follow the Group 6 conventions in TEAM_PLAN.md | Nathan | Proposed |
| 2026-12-15 | Use Chicago open data as the main dataset, because it records how long each permit took | Nathan | Proposed |
| 2026-12-15 | Clean the data with Athena instead of a Glue job, which leaves less to run and maintain | Nathan | Proposed |
| 2026-12-16 | Present Anaheim findings from the complete January to March 2026 export (1,501 rows, matching the city's report) | Nathan | Proposed |
| 2026-12-16 | Name each data file after its city, such as `chicago_2025.csv` | Nathan | Approved |
| 2026-12-16 | Sort `raw/` and `processed/` into one folder per city (`chicago/`, `anaheim/`) | Nathan | Approved |
| 2026-12-16 | Show the QuickSight dashboard as a design mockup, because the subscription is paid and account-wide | Nathan | Approved |
