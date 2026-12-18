-- One table for the dashboard (exported to Looker Studio): Chicago 2025 and Anaheim January-February 2026
CREATE OR REPLACE VIEW capstone_g6_permits.dashboard_permits AS
SELECT 'Chicago' AS city, permit_type, coalesce(neighborhood, 'Not recorded') AS area,
       issued_on, date_parse(issue_month, '%Y-%m') AS issue_month, days_to_approve
FROM capstone_g6_permits.permits_clean
WHERE issue_month LIKE '2025-%'
UNION ALL
SELECT 'Anaheim', type_of_work, coalesce(zip_code, 'Not recorded'),
       issued_on, date_parse(issue_month, '%Y-%m'), cast(days_to_approve AS double)
FROM capstone_g6_anaheim.permits_clean
WHERE issue_month < '2026-03';
