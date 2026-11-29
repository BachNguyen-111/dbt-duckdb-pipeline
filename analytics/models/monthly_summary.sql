WITH totals AS (
    SELECT
        month,
        SUM(postings) AS total_postings
    FROM {{ ref('jobs_per_month') }}
    GROUP BY month
),

remote AS (
    SELECT
        DATE_TRUNC('month', search_date) AS month,
        COUNT(*) AS remote_postings
    FROM {{ ref('job_postings') }}
    WHERE job_work_from_home IS TRUE
    GROUP BY month
)

SELECT
    totals.month,
    totals.total_postings,
    remote.remote_postings,
    ROUND(remote.remote_postings * 100.0 / totals.total_postings, 1) AS pct_remote
FROM totals
INNER JOIN remote USING (month)
ORDER BY month