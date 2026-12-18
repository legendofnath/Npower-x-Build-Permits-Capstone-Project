# Building permits data lake

AWS Solutions Architect capstone, Group 6. A data lake that shows a city permit office where building permits wait longest, built with S3, Glue, Athena and IAM.

![Architecture](docs/architecture.png)

## What we found

In Chicago's 2025 data (32,031 permits), renovations are 17% of permits but 48% of all waiting days. They average 87.6 days, against 8.4 for express permits.

## Project files

- [Live dashboard (Looker Studio)](https://datastudio.google.com/s/rFtFMw34TMU)
- [Slide deck (PDF)](docs/slide_deck.pdf), also [online](https://claude.ai/artifact/Gb7v3DcTzeR6fZ5GmsChCb)
- [Project documentation (PDF)](docs/project_documentation.pdf), also [online](https://claude.ai/artifact/S7C8t4EczHbByuDcVKboet)
- [Presenter playbook](docs/playbook/index.html): scripts and live demo steps. Open the file in a browser. Also [online](https://claude.ai/artifact/5hcB9QJbdURMg4b41YBi53)

## Data sources

- Chicago: [City of Chicago Data Portal, Building Permits](https://data.cityofchicago.org/Buildings/Building-Permits/ydr8-5enu/data_preview). The script downloads 2025 permits through the portal's API (`ydr8-5enu`), plus the Community Areas file (`igwz-8jzy`) for neighborhood names.
- Anaheim (Orange County): [City of Anaheim, Issued Building Permits](https://gis.anaheim.net/planning/issuedpermits/). Exported as CSV from the site, then uploaded to `raw/anaheim/permits/`.

## How it works

1. `scripts/g6_permits.sh` downloads permit and neighborhood files from [Chicago's open data portal](https://data.cityofchicago.org/Buildings/Building-Permits/ydr8-5enu/data_preview) into `raw/chicago/` in S3. Each city has its own folder.
2. A Glue crawler finds the columns and saves the tables in the Data Catalog.
3. Athena cleans and joins the data, and saves it as Parquet in `processed/chicago/`, split by month.
4. Athena SQL answers the questions. See `queries/demo.sql` and `queries/saved_queries.md`.
5. A Looker Studio dashboard reads the `dashboard_permits` view, exported from Athena as a CSV.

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
- Dashboard: [built in Looker Studio](https://datastudio.google.com/s/rFtFMw34TMU) (free), because QuickSight is a paid, account-wide service. It reads a CSV exported from Athena, so it doesn't update by itself. Three pages: what is happening, where to act, and a what-if slider.

![Dashboard, Chicago](docs/dashboard_chicago.png)

## Recovering after an account reset

On December 17, 2026 a reset of the class AWS account emptied the bucket, wiped CloudShell and blanked the SQL in the saved queries. The bucket, Glue role, boundary and databases survived. To recover:

1. Copy `scripts/g6_permits.sh` and `scripts/g6_anaheim.sh` into CloudShell.
2. Point the Chicago crawler at `raw/chicago/permits/` and `raw/chicago/areas/` if it shows older paths.
3. Run `bash g6_permits.sh build`.
4. Export Anaheim permits for January 1 to March 31 from the city's site, upload the CSV to CloudShell and run `bash g6_anaheim.sh build`.
5. Paste the SQL back into the saved queries listed in `queries/saved_queries.md`.

The build scripts were written with an AI assistant (Claude) and run by the team.
