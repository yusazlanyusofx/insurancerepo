-- =========================================================
-- SampleInsure Malaysia — Portfolio Analysis Queries (T-SQL / SQL Server)
-- Database: SampleInsureMalaysia (run sampleinsure_malaysia_sqlserver.sql first)
-- Fully fictional insurer, products, customers, premiums, and claims.
-- =========================================================

USE SampleInsureMalaysia;
GO

-- 1. JOINS & AGGREGATION
-- Total annual premium in force, by product
SELECT
    pr.product_name,
    pr.product_category,
    COUNT(po.policy_id)                    AS active_policies,
    ROUND(SUM(po.annual_premium), 2)       AS total_annual_premium
FROM dbo.policies po
JOIN dbo.products pr ON pr.product_id = po.product_id
WHERE po.status = 'Active'
GROUP BY pr.product_name, pr.product_category
ORDER BY total_annual_premium DESC;
GO

-- 2. JOINS & AGGREGATION
-- Premium collected (actually paid) by agent, ranked, top 10
SELECT TOP 10
    a.agent_name,
    b.branch_name,
    COUNT(DISTINCT po.policy_id)           AS policies_sold,
    ROUND(SUM(pp.amount_paid), 2)          AS premium_collected
FROM dbo.agents a
JOIN dbo.policies po       ON po.agent_id = a.agent_id
JOIN dbo.premiums_paid pp  ON pp.policy_id = po.policy_id AND pp.amount_paid IS NOT NULL
JOIN dbo.branches b        ON b.branch_id = a.branch_id
GROUP BY a.agent_name, b.branch_name
ORDER BY premium_collected DESC;
GO

-- 3. WINDOW FUNCTION
-- Rank agents by premium collected within their own branch
WITH agent_premium AS (
    SELECT
        a.agent_id,
        a.agent_name,
        b.branch_name,
        SUM(pp.amount_paid) AS total_collected
    FROM dbo.agents a
    JOIN dbo.policies po       ON po.agent_id = a.agent_id
    JOIN dbo.premiums_paid pp  ON pp.policy_id = po.policy_id AND pp.amount_paid IS NOT NULL
    JOIN dbo.branches b        ON b.branch_id = a.branch_id
    GROUP BY a.agent_id, a.agent_name, b.branch_name
)
SELECT
    branch_name,
    agent_name,
    ROUND(total_collected, 2) AS total_collected,
    RANK() OVER (PARTITION BY branch_name ORDER BY total_collected DESC) AS branch_rank
FROM agent_premium
ORDER BY branch_name, branch_rank;
GO

-- 4. WINDOW FUNCTION
-- Running total of premium paid per customer, over time
SELECT
    c.customer_name,
    pp.payment_date,
    pp.amount_paid,
    ROUND(SUM(pp.amount_paid) OVER (
        PARTITION BY c.customer_id ORDER BY pp.payment_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ), 2) AS running_total_paid
FROM dbo.premiums_paid pp
JOIN dbo.policies po  ON po.policy_id = pp.policy_id
JOIN dbo.customers c  ON c.customer_id = po.customer_id
WHERE pp.amount_paid IS NOT NULL
ORDER BY c.customer_name, pp.payment_date;
GO

-- 5. CTE — Claims Ratio per Product (claims paid ÷ premiums collected)
WITH premium_by_product AS (
    SELECT po.product_id, SUM(pp.amount_paid) AS total_premium
    FROM dbo.policies po
    JOIN dbo.premiums_paid pp ON pp.policy_id = po.policy_id AND pp.amount_paid IS NOT NULL
    GROUP BY po.product_id
),
claims_by_product AS (
    SELECT po.product_id, SUM(cl.approved_amount) AS total_claims_paid
    FROM dbo.policies po
    JOIN dbo.claims cl ON cl.policy_id = po.policy_id AND cl.claim_status = 'Approved'
    GROUP BY po.product_id
)
SELECT
    pr.product_name,
    ROUND(COALESCE(pbp.total_premium, 0), 2)      AS premium_collected,
    ROUND(COALESCE(cbp.total_claims_paid, 0), 2)  AS claims_paid,
    ROUND(
        COALESCE(cbp.total_claims_paid, 0) * 1.0 / NULLIF(pbp.total_premium, 0), 4
    ) AS claims_ratio
FROM dbo.products pr
LEFT JOIN premium_by_product pbp ON pbp.product_id = pr.product_id
LEFT JOIN claims_by_product cbp  ON cbp.product_id = pr.product_id
ORDER BY claims_ratio DESC;
GO

-- 6. DATE LOGIC — Lapse detection
-- Policies with a premium overdue by more than 30 days and still marked Active
-- (Reference "today" is fixed at 2026-07-21 to match the generated dataset)
SELECT
    po.policy_number,
    c.customer_name,
    pr.product_name,
    pp.due_date,
    DATEDIFF(day, pp.due_date, '2026-07-21') AS days_overdue
FROM dbo.premiums_paid pp
JOIN dbo.policies po  ON po.policy_id = pp.policy_id
JOIN dbo.customers c  ON c.customer_id = po.customer_id
JOIN dbo.products pr  ON pr.product_id = po.product_id
WHERE pp.amount_paid IS NULL
  AND po.status = 'Active'
  AND DATEDIFF(day, pp.due_date, '2026-07-21') > 30
ORDER BY days_overdue DESC;
GO

-- 7. DATE LOGIC — Persistency rate by signup-year cohort
-- (% of policies from each cohort year that are still Active)
SELECT
    YEAR(po.start_date) AS cohort_year,
    COUNT(*)                                            AS total_policies,
    SUM(CASE WHEN po.status = 'Active' THEN 1 ELSE 0 END) AS still_active,
    ROUND(100.0 * SUM(CASE WHEN po.status = 'Active' THEN 1 ELSE 0 END) / COUNT(*), 1) AS persistency_pct
FROM dbo.policies po
GROUP BY YEAR(po.start_date)
ORDER BY cohort_year;
GO

-- 8. CASE / SEGMENTATION
-- Customer segmentation: High-Value, At-Risk of Lapse, Cross-sell candidate
WITH customer_summary AS (
    SELECT
        c.customer_id,
        c.customer_name,
        COUNT(DISTINCT po.policy_id)               AS policy_count,
        SUM(po.annual_premium)                     AS total_annual_premium,
        SUM(CASE WHEN po.status = 'Lapsed' THEN 1 ELSE 0 END) AS lapsed_count
    FROM dbo.customers c
    JOIN dbo.policies po ON po.customer_id = c.customer_id
    GROUP BY c.customer_id, c.customer_name
)
SELECT
    customer_name,
    policy_count,
    ROUND(total_annual_premium, 2) AS total_annual_premium,
    CASE
        WHEN lapsed_count > 0 THEN 'At-Risk (has lapsed policy)'
        WHEN total_annual_premium >= 8000 THEN 'High-Value'
        WHEN policy_count = 1 THEN 'Cross-sell Candidate'
        ELSE 'Standard'
    END AS segment
FROM customer_summary
ORDER BY total_annual_premium DESC;
GO

-- 9. DATA QUALITY CHECK — Duplicate policy numbers (should return 0 rows)
SELECT policy_number, COUNT(*) AS cnt
FROM dbo.policies
GROUP BY policy_number
HAVING COUNT(*) > 1;
GO

-- 10. DATA QUALITY CHECK — Orphaned claims (claim references a non-existent policy)
SELECT cl.claim_id, cl.policy_id
FROM dbo.claims cl
LEFT JOIN dbo.policies po ON po.policy_id = cl.policy_id
WHERE po.policy_id IS NULL;
GO

-- 11. CLAIMS PROCESSING PERFORMANCE
-- Average claim processing time by claim type, approved claims only
SELECT
    claim_type,
    COUNT(*)                       AS approved_claims,
    ROUND(AVG(processing_days * 1.0), 1) AS avg_processing_days,
    ROUND(AVG(approved_amount), 2) AS avg_approved_amount
FROM dbo.claims
WHERE claim_status = 'Approved'
GROUP BY claim_type
ORDER BY avg_processing_days DESC;
GO

-- 12. PAYMENT METHOD ADOPTION
-- Distribution of premium payments by method (e.g. DuitNow QR uptake)
SELECT
    payment_method,
    COUNT(*)                                              AS num_payments,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM dbo.premiums_paid WHERE amount_paid IS NOT NULL), 1) AS pct_of_payments
FROM dbo.premiums_paid
WHERE amount_paid IS NOT NULL
GROUP BY payment_method
ORDER BY num_payments DESC;
GO
