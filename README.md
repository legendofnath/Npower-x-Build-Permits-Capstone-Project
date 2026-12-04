# Npower-x-Build-Permits-Capstone-Project.
AWS Solutions Architect capstone: a data lake and analytics dashboard for city building permit processing times. Built on S3, Glue, Athena, and QuickSight, with IAM and CloudTrail security.

## Project summary

**Problem:** City permit offices need to know where building permits take longest to approve, but the data sits in separate permit, inspection, and zoning records.

**Audience:** The city permit office manager, who uses the dashboard to find slow neighborhoods and permit types.

**Approach:**
1. Store raw permit, inspection, and parcel/zoning files in S3 (`raw/`), unchanged.
2. Catalog the files with a Glue crawler so Athena can query them.
3. Clean and join the datasets with a Glue job, and write partitioned Parquet to `processed/`.
4. Aggregate with Athena SQL: average days to approve by permit type, approval rate by zone, and inspection failures by month.
5. Show the results in a QuickSight dashboard.

**Security:** Scoped IAM roles for each service, encryption at rest on S3, and CloudTrail logging.

**Status:** Planning and initial setup.
