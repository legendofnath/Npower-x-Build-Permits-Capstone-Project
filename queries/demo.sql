-- Query A: run before and after the new file lands in raw/chicago/permits/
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

-- Query D: average wait by type of work, Anaheim, January-February 2026
SELECT type_of_work, count(*) AS permits, round(avg(days_to_approve), 1) AS avg_days
FROM capstone_g6_anaheim.permits_clean
WHERE issue_month < '2026-03'
GROUP BY type_of_work HAVING count(*) >= 30
ORDER BY avg_days DESC;
