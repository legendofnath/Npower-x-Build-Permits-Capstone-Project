# Athena saved queries

These are saved in the Athena console. The SQL is in `demo.sql` and `dashboard_view.sql`.

| Saved query | SQL | Expected result |
|---|---|---|
| `g6-1-Count query` | Query A | 32,032 before the demo, 33,961 after |
| `g6-2-Findings` | Query B | New construction 96.0 days, renovation 87.6 |
| `g6-3-orange-county` | Query D | Residential additions 254.4 days, tenant improvements 167.6 |
| `dashboard_permits_lookerstudio.google.com` | `SELECT * FROM capstone_g6_permits.dashboard_permits;` | Chicago and Anaheim rows for the dashboard |

Before running them in the console, set the query results location to `s3://capstone-g6-permits-lake-1296/athena-results/` and turn **Reuse query results** off.
