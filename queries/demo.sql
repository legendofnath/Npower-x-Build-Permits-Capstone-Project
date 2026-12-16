-- Query A: run before and after the new file lands in raw/permits/
SELECT count(*) AS permits FROM capstone_g6_permits.permits;

-- Query B: average wait by permit type, 2025
SELECT permit_type, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days
FROM capstone_g6_permits.permits_clean
WHERE issue_month LIKE '2025-%'
GROUP BY permit_type ORDER BY avg_days DESC;

-- Query C: slowest neighborhoods with 300+ permits, 2025
SELECT neighborhood, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days
FROM capstone_g6_permits.permits_clean
WHERE issue_month LIKE '2025-%' AND neighborhood IS NOT NULL
GROUP BY neighborhood HAVING count(*) >= 300
ORDER BY avg_days DESC LIMIT 6;
