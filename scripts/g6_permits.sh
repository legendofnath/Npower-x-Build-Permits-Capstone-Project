#!/bin/bash
# Group 6 - Building permits data lake
# Run in AWS CloudShell, region us-east-1, signed in as Group_6.
#
#   bash g6_permits.sh build     load data, crawl, clean, query (safe to re-run)
#   bash g6_permits.sh demo      live demo: January 2026 arrives in the lake
#   bash g6_permits.sh results   print the three results again
#   bash g6_permits.sh reset     undo the demo so it can be shown again
#   bash g6_permits.sh cleanup   AFTER grading: delete the crawler, tables and files

BUCKET="capstone-g6-permits-lake-1296"
ROLE="capstone-g6-glue-permits"
DB="capstone_g6_permits"
CRAWLER="capstone-g6-permits-crawler"
export AWS_DEFAULT_REGION="us-east-1" AWS_PAGER=""
PORTAL="https://data.cityofchicago.org/resource"
FIELDS="id,permit_type,application_start_date,issue_date,processing_time,reported_cost,community_area"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

say()  { echo; echo "== $*"; }
stop() { echo; echo "STOPPED: $*"; echo "Copy everything above and send it to Claude."; exit 1; }

# Run SQL in Athena, wait for it, print the result rows.
q() {
  local id state
  id=$(aws athena start-query-execution --query-string "$1" \
        --result-configuration "OutputLocation=s3://$BUCKET/athena-results/" \
        --query QueryExecutionId --output text) || return 1
  while true; do
    state=$(aws athena get-query-execution --query-execution-id "$id" \
        --query QueryExecution.Status.State --output text) || return 1
    case "$state" in
      SUCCEEDED) break ;;
      FAILED|CANCELLED)
        aws athena get-query-execution --query-execution-id "$id" \
          --query QueryExecution.Status.StateChangeReason --output text
        return 1 ;;
    esac
    sleep 2
  done
  [ "$2" = "quiet" ] && return 0
  aws athena get-query-results --query-execution-id "$id" --output json | python3 -c '
import json, sys
rows = [[c.get("VarCharValue", "") for c in r["Data"]] for r in json.load(sys.stdin)["ResultSet"]["Rows"]]
w = [max(len(r[i]) for r in rows) for i in range(len(rows[0]))] if rows else []
for r in rows: print("  " + "  ".join(v.ljust(n) for v, n in zip(r, w)))'
}

# Download a CSV from the city portal and drop the quote marks Glue trips on.
fetch() { # url-path, select, where, outfile
  curl -sS --fail --retry 3 -G "$PORTAL/$1.csv" \
    --data-urlencode "\$select=$2" --data-urlencode "\$where=$3" \
    --data-urlencode "\$limit=100000" -o "$WORK/in.csv" || return 1
  python3 - "$WORK/in.csv" "$4" <<'PY'
import csv, sys
rows = list(csv.reader(open(sys.argv[1], encoding="utf-8", newline="")))
if len(rows) < 2: sys.exit("The download was empty.")
with open(sys.argv[2], "w", encoding="utf-8") as f:
    for r in rows:
        f.write(",".join(v.replace(",", " ").replace("\n", " ") for v in r) + "\n")
print(f"  {len(rows)-1:,} rows")
PY
}

CLEAN_SELECT="
SELECT cast(p.id AS varchar) AS permit_id,
       regexp_replace(cast(p.permit_type AS varchar), '^PERMIT [^A-Z]+ ', '') AS permit_type,
       try_cast(substr(cast(p.application_start_date AS varchar), 1, 10) AS date) AS applied_on,
       try_cast(substr(cast(p.issue_date AS varchar), 1, 10) AS date) AS issued_on,
       try_cast(cast(p.processing_time AS varchar) AS double) AS days_to_approve,
       try_cast(cast(p.reported_cost AS varchar) AS double) AS reported_cost,
       cast(a.area_name AS varchar) AS neighborhood,
       substr(cast(p.issue_date AS varchar), 1, 7) AS issue_month
FROM $DB.permits p
LEFT JOIN $DB.areas a
  ON try_cast(cast(p.community_area AS varchar) AS double) = try_cast(cast(a.area_num AS varchar) AS double)
WHERE try_cast(cast(p.processing_time AS varchar) AS double) IS NOT NULL"

Q_TYPE="SELECT permit_type, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days
FROM $DB.permits_clean WHERE issue_month LIKE '2025-%'
GROUP BY permit_type ORDER BY avg_days DESC"
Q_AREA="SELECT neighborhood, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days
FROM $DB.permits_clean WHERE issue_month LIKE '2025-%' AND neighborhood IS NOT NULL
GROUP BY neighborhood HAVING count(*) >= 300 ORDER BY avg_days DESC LIMIT 6"
Q_MONTH="SELECT issue_month, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days
FROM $DB.permits_clean GROUP BY issue_month ORDER BY issue_month"

results() {
  say "Which permit types are slowest? (2025)";      q "$Q_TYPE"  || stop "query failed"
  say "Which neighborhoods wait longest? (2025, 300+ permits)"; q "$Q_AREA" || stop "query failed"
  say "Permits by month";                            q "$Q_MONTH" || stop "query failed"
}

reset_demo() {
  aws s3 rm "s3://$BUCKET/raw/chicago/permits/chicago_2026_01.csv" --only-show-errors
  aws s3 rm "s3://$BUCKET/processed/chicago/issue_month=2026-01/" --recursive --only-show-errors
}

# True if Glue has the table with the expected column names.
table_ok() {
  aws glue get-table --database-name "$DB" --name "$1" \
    --query 'Table.StorageDescriptor.Columns[].Name' --output text 2>/dev/null | grep -qw "$2"
}

build() {
  say "1/6 Checking the bucket and role the team made"
  aws s3api head-bucket --bucket "$BUCKET" || stop "cannot reach bucket $BUCKET"
  aws iam get-role --role-name "$ROLE" --query 'Role.[RoleName,PermissionsBoundary.PermissionsBoundaryArn]' \
    --output text || stop "cannot find role $ROLE"
  echo "  policies already on the role:"
  aws iam list-attached-role-policies --role-name "$ROLE" --query 'AttachedPolicies[].PolicyName' --output text
  aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true \
    || echo "  note: could not set the public access block"
  aws s3api put-bucket-tagging --bucket "$BUCKET" \
    --tagging 'TagSet=[{Key=Project,Value=Capstone},{Key=Owner,Value=Group_6}]' || echo "  note: could not tag the bucket"

  say "2/6 Downloading Chicago permits straight into S3"
  fetch ydr8-5enu "$FIELDS" "issue_date between '2025-01-01T00:00:00' and '2025-12-31T23:59:59'" "$WORK/y.csv" || stop "permit download failed"
  fetch ydr8-5enu "$FIELDS" "issue_date between '2026-01-01T00:00:00' and '2026-01-31T23:59:59'" "$WORK/j.csv" || stop "January download failed"
  fetch igwz-8jzy "area_numbe as area_num,community as area_name" "area_numbe is not null" "$WORK/a.csv" || stop "neighborhood download failed"
  reset_demo
  aws s3 cp "$WORK/y.csv" "s3://$BUCKET/raw/chicago/permits/chicago_2025.csv" --only-show-errors || stop "upload failed"
  aws s3 cp "$WORK/a.csv" "s3://$BUCKET/raw/chicago/areas/chicago_areas.csv" --only-show-errors || stop "upload failed"
  aws s3 cp "$WORK/j.csv" "s3://$BUCKET/incoming/chicago_2026_01.csv" --only-show-errors || stop "upload failed"
  aws s3 ls "s3://$BUCKET/raw/" --recursive --human-readable

  say "3/6 Giving the Glue role access to this bucket only"
  aws iam attach-role-policy --role-name "$ROLE" \
    --policy-arn arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole || echo "  note: could not attach AWSGlueServiceRole"
  aws iam put-role-policy --role-name "$ROLE" --policy-name g6-permits-bucket-read --policy-document "{
    \"Version\":\"2012-10-17\",\"Statement\":[
     {\"Effect\":\"Allow\",\"Action\":\"s3:GetObject\",\"Resource\":\"arn:aws:s3:::$BUCKET/raw/*\"},
     {\"Effect\":\"Allow\",\"Action\":\"s3:ListBucket\",\"Resource\":\"arn:aws:s3:::$BUCKET\"}]}" \
    || echo "  note: could not add the bucket policy"
  sleep 10

  say "4/6 Running the Glue crawler (usually 1-3 minutes)"
  aws glue get-database --name "$DB" >/dev/null 2>&1 || aws glue create-database --database-input "Name=$DB" || stop "cannot create the Glue database"
  if ! aws glue get-crawler --name "$CRAWLER" >/dev/null 2>&1; then
    aws glue create-crawler --name "$CRAWLER" --role "$ROLE" --database-name "$DB" \
      --targets "S3Targets=[{Path=s3://$BUCKET/raw/chicago/permits/},{Path=s3://$BUCKET/raw/chicago/areas/}]" \
      --tags Project=Capstone,Owner=Group_6 || echo "  note: could not create the crawler"
  fi
  if aws glue start-crawler --name "$CRAWLER"; then
    for _ in $(seq 1 60); do
      sleep 10
      s=$(aws glue get-crawler --name "$CRAWLER" --query Crawler.State --output text)
      echo "  crawler: $s"
      [ "$s" = "READY" ] && break
    done
    aws glue get-crawler --name "$CRAWLER" --query 'Crawler.LastCrawl.[Status,ErrorMessage]' --output text
  fi
  CRAWLED=yes
  if ! table_ok permits processing_time; then
    CRAWLED=no
    aws glue delete-table --database-name "$DB" --name permits 2>/dev/null
    q "CREATE EXTERNAL TABLE $DB.permits (id string, permit_type string, application_start_date string, issue_date string, processing_time string, reported_cost string, community_area string)
       ROW FORMAT DELIMITED FIELDS TERMINATED BY ',' LOCATION 's3://$BUCKET/raw/chicago/permits/'
       TBLPROPERTIES ('skip.header.line.count'='1')" quiet || stop "cannot create the permits table"
  fi
  if ! table_ok areas area_name; then
    CRAWLED=no
    aws glue delete-table --database-name "$DB" --name areas 2>/dev/null
    q "CREATE EXTERNAL TABLE $DB.areas (area_num string, area_name string)
       ROW FORMAT DELIMITED FIELDS TERMINATED BY ',' LOCATION 's3://$BUCKET/raw/chicago/areas/'
       TBLPROPERTIES ('skip.header.line.count'='1')" quiet || stop "cannot create the areas table"
  fi

  say "5/6 Cleaning the data into Parquet with Athena"
  q "DROP TABLE IF EXISTS $DB.permits_clean" quiet || stop "cannot drop the old table"
  aws s3 rm "s3://$BUCKET/processed/chicago/" --recursive --only-show-errors
  q "CREATE TABLE $DB.permits_clean WITH (format='PARQUET', external_location='s3://$BUCKET/processed/chicago/', partitioned_by=ARRAY['issue_month']) AS $CLEAN_SELECT" quiet || stop "the cleaning step failed"

  say "6/6 Results"
  results
  say "DONE. The pipeline works."
  if [ "$CRAWLED" = yes ]; then echo "Crawler: worked, it created both raw tables."
  else echo "Crawler: did NOT create the raw tables, so the script made them with SQL. Send this output to Claude before presenting."; fi
}

demo() {
  reset_demo
  say "BEFORE: the latest months in the lake"
  q "SELECT issue_month, count(*) AS permits FROM $DB.permits_clean GROUP BY issue_month ORDER BY issue_month DESC LIMIT 3" || stop "query failed"
  say "A new file arrives in S3: January 2026"
  aws s3 cp "s3://$BUCKET/incoming/chicago_2026_01.csv" "s3://$BUCKET/raw/chicago/permits/chicago_2026_01.csv" || stop "copy failed"
  say "Athena cleans the new rows into Parquet"
  q "INSERT INTO $DB.permits_clean $CLEAN_SELECT AND substr(cast(p.issue_date AS varchar), 1, 7) = '2026-01'" quiet || stop "insert failed"
  say "AFTER: January is in the results"
  q "SELECT issue_month, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days FROM $DB.permits_clean GROUP BY issue_month ORDER BY issue_month DESC LIMIT 3" || stop "query failed"
}

cleanup() {
  echo "This permanently deletes the crawler, the $DB tables and every file in $BUCKET."
  read -r -p "Type DELETE to continue: " a
  [ "$a" = "DELETE" ] || { echo "Nothing was deleted."; exit 0; }
  aws glue delete-crawler --name "$CRAWLER"
  aws glue delete-database --name "$DB"
  aws s3 rm "s3://$BUCKET/" --recursive --only-show-errors
  echo "Done. The empty bucket and the IAM role are still there; delete them in the console."
}

case "$1" in
  build) build ;;
  demo) demo ;;
  results) results ;;
  reset) reset_demo; echo "Demo reset." ;;
  cleanup) cleanup ;;
  *) echo "Use: bash g6_permits.sh build | demo | results | reset | cleanup" ;;
esac
