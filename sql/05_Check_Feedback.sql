USE ist659_nyse_project;
GO

-- Rule 1: each executed sale must leave a nonnegative balance at that point.
WITH trade_history AS (
    SELECT transaction_type,
           SUM(CASE WHEN transaction_type = 'BUY' THEN CAST(quantity AS BIGINT)
                    ELSE -CAST(quantity AS BIGINT) END) OVER (
               PARTITION BY portfolio_id, company_id
               ORDER BY transaction_datetime, transaction_id
               ROWS UNBOUNDED PRECEDING
           ) AS shares_after_trade
    FROM dbo.transactions
    WHERE status = 'Executed'
)
SELECT COUNT(*) AS executed_sales,
       COUNT(CASE WHEN shares_after_trade < 0 THEN 1 END) AS uncovered_sales
FROM trade_history
WHERE transaction_type = 'SELL';

-- Each October seed trade should have exactly one CREATED event.
WITH creation_events AS (
    SELECT transaction_id, COUNT(*) AS created_count
    FROM dbo.transaction_audit
    WHERE audit_action = 'CREATED'
    GROUP BY transaction_id
)
SELECT COUNT(*) AS october_trades,
       COUNT(CASE WHEN a.created_count = 1 THEN 1 END) AS trades_with_one_created_event
FROM dbo.transactions AS t
LEFT JOIN creation_events AS a ON a.transaction_id = t.transaction_id
WHERE t.transaction_datetime >= '20261001' AND t.transaction_datetime < '20261101';

-- Inspect the portfolio/company pair from the instructor's example on a fresh load.
SELECT transaction_ref, transaction_datetime, transaction_type, quantity, price_per_share
FROM dbo.transactions
WHERE portfolio_id = 5 AND company_id = 1
ORDER BY transaction_datetime, transaction_id;
GO
