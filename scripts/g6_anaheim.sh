#!/bin/bash
# Group 6 - Anaheim (Orange County) building permits data lake
# Run in AWS CloudShell, region us-east-1, signed in as Group_6.
# First upload the CSV exported from https://gis.anaheim.net/planning/issuedpermits/
#
#   bash g6_anaheim.sh build     load, crawl, clean, query (safe to re-run)
#   bash g6_anaheim.sh demo      backup demo: March 2026 arrives in the lake
#   bash g6_anaheim.sh results   print the results again
#   bash g6_anaheim.sh reset     undo the demo so it can be shown again
#
# The Chicago tables from g6_permits.sh are not touched.

BUCKET="capstone-g6-permits-lake-1296"
ROLE="capstone-g6-glue-permits"
DB="capstone_g6_anaheim"
CRAWLER="capstone-g6-anaheim-crawler"
RAW="raw/anaheim/permits"
CLEAN="processed/anaheim"
DEC="anaheim_2026_03.csv"
export AWS_DEFAULT_REGION="us-east-1" AWS_PAGER=""
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

say()  { echo; echo "== $*"; }
stop() { echo; echo "STOPPED: $*"; echo "Copy everything above and send it to Claude."; exit 1; }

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

# Keep only the columns we need, drop names, phones and street addresses,
# and split the export into January-February and March.
prepare() {
  python3 - "$1" "$WORK/base.csv" "$WORK/dec.csv" <<'PY'
import csv, re, sys
from datetime import datetime, timezone
csv.field_size_limit(10**7)
rows = list(csv.reader(open(sys.argv[1], encoding="utf-8-sig", errors="replace", newline="")))
if len(rows) < 2: sys.exit("The export is empty.")
if len(rows) > 1990: sys.exit("  The city export stops at 2,000 rows and this file hit that limit. Export 01/01/2026 to 03/31/2026 instead.")
norm = lambda s: re.sub(r"[^a-z]", "", s.lower())
head = [norm(h) for h in rows[0]]
want = {"permit_number": "casenumber", "permit_status": "casestatus", "zip_code": "address",
        "application_received": "applicationreceived", "permit_issued": "permitissued",
        "property_use": "comres", "job_valuation": "jobvaluation", "type_of_work": "typeofwork"}
missing = [v for v in want.values() if v not in head]
if missing:
    print("  Columns in your file:", " | ".join(rows[0]))
    sys.exit("  These columns were not found: " + ", ".join(missing))
pos = {k: head.index(v) for k, v in want.items()}

def day(v):
    v = v.strip()
    if re.fullmatch(r"\d{12,13}", v):
        return datetime.fromtimestamp(int(v) / 1000, timezone.utc).strftime("%Y-%m-%d")
    for pat, fmt in ((r"\d{1,2}/\d{1,2}/\d{4}", "%m/%d/%Y"), (r"\d{4}-\d{2}-\d{2}", "%Y-%m-%d")):
        m = re.match(pat, v)
        if m: return datetime.strptime(m.group(), fmt).strftime("%Y-%m-%d")
    return ""

base, dec, skipped = [], [], 0
for r in rows[1:]:
    if len(r) <= max(pos.values()): skipped += 1; continue
    rec = {k: r[i].strip() for k, i in pos.items()}
    rec["application_received"], rec["permit_issued"] = day(rec["application_received"]), day(rec["permit_issued"])
    z = re.findall(r"\b9\d{4}\b", rec["zip_code"]); rec["zip_code"] = z[-1] if z else ""
    rec["job_valuation"] = re.sub(r"[^0-9.]", "", rec["job_valuation"])
    line = ",".join(re.sub(r"[,\r\n\"]+", " ", rec[k]) for k in want)
    if rec["permit_issued"].startswith("2026-03"): dec.append(line)
    elif "2026-01" <= rec["permit_issued"] < "2026-03": base.append(line)
    else: skipped += 1
for path, data in ((sys.argv[2], base), (sys.argv[3], dec)):
    open(path, "w", encoding="utf-8").write("\n".join([",".join(want)] + data) + "\n")
print(f"  January-February: {len(base):,} permits")
print(f"  March:         {len(dec):,} permits")
print(f"  Skipped:          {skipped:,} rows")
if not base or not dec:
    sys.exit("  Need both January-February and March. Export 01/01/2026 to 03/31/2026.")
PY
}

CLEAN_SELECT="
SELECT * FROM (
  SELECT cast(permit_number AS varchar) AS permit_number,
         cast(permit_status AS varchar) AS permit_status,
         coalesce(nullif(trim(cast(type_of_work AS varchar)), ''), 'Not recorded') AS type_of_work,
         coalesce(nullif(trim(cast(property_use AS varchar)), ''), 'Not recorded') AS property_use,
         cast(zip_code AS varchar) AS zip_code,
         try_cast(cast(job_valuation AS varchar) AS double) AS job_valuation,
         try_cast(substr(cast(application_received AS varchar), 1, 10) AS date) AS applied_on,
         try_cast(substr(cast(permit_issued AS varchar), 1, 10) AS date) AS issued_on,
         date_diff('day', try_cast(substr(cast(application_received AS varchar), 1, 10) AS date),
                          try_cast(substr(cast(permit_issued AS varchar), 1, 10) AS date)) AS days_to_approve,
         substr(cast(permit_issued AS varchar), 1, 7) AS issue_month
  FROM $DB.permits
) t WHERE days_to_approve >= 0"

NUMS="count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days, approx_percentile(days_to_approve, 0.5) AS median_days"
BASE="FROM $DB.permits_clean WHERE issue_month < '2026-03'"

results() {
  say "Overall, January-February 2026"
  q "SELECT $NUMS, round(100.0 * count_if(days_to_approve = 0) / count(*), 1) AS pct_same_day, sum(days_to_approve) AS total_days $BASE" || stop "query failed"
  say "By type of work (30+ permits)"
  q "SELECT type_of_work, $NUMS, sum(days_to_approve) AS total_days $BASE GROUP BY type_of_work HAVING count(*) >= 30 ORDER BY avg_days DESC LIMIT 15" || stop "query failed"
  say "Commercial or residential"
  q "SELECT property_use, $NUMS, sum(days_to_approve) AS total_days $BASE GROUP BY property_use ORDER BY permits DESC" || stop "query failed"
  say "By ZIP code (30+ permits)"
  q "SELECT zip_code, $NUMS $BASE GROUP BY zip_code HAVING count(*) >= 30 ORDER BY avg_days DESC" || stop "query failed"
  say "By month"
  q "SELECT issue_month, $NUMS FROM $DB.permits_clean GROUP BY issue_month ORDER BY issue_month" || stop "query failed"
}

reset_demo() {
  aws s3 rm "s3://$BUCKET/$RAW/$DEC" --only-show-errors
  aws s3 rm "s3://$BUCKET/$CLEAN/issue_month=2026-03/" --recursive --only-show-errors
}

build() {
  say "1/5 Reading the Anaheim export"
  FILE=$(ls -t "$HOME"/BuildingPermits*.csv 2>/dev/null | head -1)
  [ -n "$FILE" ] || stop "no BuildingPermits CSV found. Use Actions > Upload file first."
  echo "  using: $FILE"
  prepare "$FILE" || stop "could not read the export"

  say "2/5 Uploading to S3"
  reset_demo
  aws s3 cp "$WORK/base.csv" "s3://$BUCKET/$RAW/anaheim_2026_01_to_02.csv" --only-show-errors || stop "upload failed"
  aws s3 cp "$WORK/dec.csv" "s3://$BUCKET/incoming/$DEC" --only-show-errors || stop "upload failed"
  aws s3 ls "s3://$BUCKET/raw/anaheim/" --recursive --human-readable

  say "3/5 Running the Glue crawler (usually 1-3 minutes)"
  aws glue get-database --name "$DB" >/dev/null 2>&1 || aws glue create-database --database-input "Name=$DB" || stop "cannot create the Glue database"
  if ! aws glue get-crawler --name "$CRAWLER" >/dev/null 2>&1; then
    aws glue create-crawler --name "$CRAWLER" --role "$ROLE" --database-name "$DB" \
      --targets "S3Targets=[{Path=s3://$BUCKET/$RAW/}]" \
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
  if ! aws glue get-table --database-name "$DB" --name permits --query 'Table.StorageDescriptor.Columns[].Name' \
       --output text 2>/dev/null | grep -qw type_of_work; then
    CRAWLED=no
    aws glue delete-table --database-name "$DB" --name permits 2>/dev/null
    q "CREATE EXTERNAL TABLE $DB.permits (permit_number string, permit_status string, zip_code string, application_received string, permit_issued string, property_use string, job_valuation string, type_of_work string)
       ROW FORMAT DELIMITED FIELDS TERMINATED BY ',' LOCATION 's3://$BUCKET/$RAW/'
       TBLPROPERTIES ('skip.header.line.count'='1')" quiet || stop "cannot create the permits table"
  fi

  say "4/5 Cleaning the data into Parquet with Athena"
  q "DROP TABLE IF EXISTS $DB.permits_clean" quiet || stop "cannot drop the old table"
  aws s3 rm "s3://$BUCKET/$CLEAN/" --recursive --only-show-errors
  q "CREATE TABLE $DB.permits_clean WITH (format='PARQUET', external_location='s3://$BUCKET/$CLEAN/', partitioned_by=ARRAY['issue_month']) AS $CLEAN_SELECT" quiet || stop "the cleaning step failed"

  say "5/5 Results"
  results
  say "Raw row count (this is the BEFORE number for the live demo)"
  q "SELECT count(*) AS raw_permits FROM $DB.permits" || stop "query failed"
  say "DONE. Anaheim is loaded."
  [ "$CRAWLED" = yes ] && echo "Crawler: worked." || echo "Crawler: did NOT create the table, so the script made it with SQL."
  echo "Copy everything above and send it to Claude to update the slides."
}

demo() {
  reset_demo
  say "BEFORE"
  q "SELECT issue_month, $NUMS FROM $DB.permits_clean GROUP BY issue_month ORDER BY issue_month DESC LIMIT 3" || stop "query failed"
  say "A new file arrives in S3: March 2026"
  aws s3 cp "s3://$BUCKET/incoming/$DEC" "s3://$BUCKET/$RAW/$DEC" || stop "copy failed"
  say "Athena cleans the new rows into Parquet"
  q "INSERT INTO $DB.permits_clean $CLEAN_SELECT AND issue_month = '2026-03'" quiet || stop "insert failed"
  say "AFTER"
  q "SELECT issue_month, $NUMS FROM $DB.permits_clean GROUP BY issue_month ORDER BY issue_month DESC LIMIT 3" || stop "query failed"
}

case "$1" in
  build) build ;;
  demo) demo ;;
  results) results ;;
  reset) reset_demo; echo "Demo reset." ;;
  *) echo "Use: bash g6_anaheim.sh build | demo | results | reset" ;;
esac
