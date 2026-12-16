# Building permits data lake

AWS Solutions Architect capstone, Group 6. A data lake that shows a city permit office where building permits wait longest, built with S3, Glue, Athena and IAM.

![Architecture](docs/architecture.png)

## What we found

In Chicago's 2025 data (32,031 permits), renovations are 17% of permits but 48% of all waiting days. They average 87.6 days, against 8.4 for express permits.

## How it works

1. `scripts/g6_permits.sh` downloads permit and neighborhood files from Chicago's open data portal into `raw/chicago/` in S3. Each city has its own folder.
2. A Glue crawler finds the columns and saves the tables in the Data Catalog.
3. Athena cleans and joins the data, and saves it as Parquet in `processed/chicago/`, split by month.
4. Athena SQL answers the questions. See `queries/demo.sql`.

## Run it

In CloudShell, us-east-1:

```
bash g6_permits.sh build     # load, crawl, clean, query
bash g6_permits.sh demo      # add January 2026 and show the change
bash g6_permits.sh reset     # undo the demo
bash g6_permits.sh cleanup   # permanently delete the crawler, tables and files
```

## Status

- Chicago: built and tested in AWS, December 2026.
- Anaheim (Orange County): loaded with `scripts/g6_anaheim.sh`, 892 permits from January and February 2026. Residential additions wait longest, 254.4 days on average. The city's CSV stops at 2,000 rows, so export no more than three months at a time.
- Dashboard (QuickSight): not built.

The build scripts were written with an AI assistant (Claude) and run by the team.
