USE ist659_nyse_project;
GO

INSERT INTO dbo.sectors (sector_name)
SELECT source.sector_name
FROM (
    VALUES
        ('Technology'),
        ('Healthcare'),
        ('Financial Services'),
        ('Consumer Cyclical'),
        ('Communication Services'),
        ('Energy')
) AS source(sector_name)
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.sectors AS existing
    WHERE existing.sector_name = source.sector_name
);
GO

INSERT INTO dbo.investors (
    investor_name,
    email,
    created_date
)
SELECT
    source.investor_name,
    source.email,
    source.created_date
FROM (
    VALUES
        ('Ava Morgan', 'ava.morgan@portfolio.com', CAST('2025-01-10' AS DATE)),
        ('Marcus Chen', 'marcus.chen@portfolio.com', CAST('2025-02-15' AS DATE)),
        ('Priya Kapoor', 'priya.kapoor@portfolio.com', CAST('2025-03-20' AS DATE)),
        ('Diego Herrera', 'diego.herrera@portfolio.com', CAST('2025-04-12' AS DATE)),
        ('Hannah Olsen', 'hannah.olsen@portfolio.com', CAST('2025-05-08' AS DATE)),
        ('Liam Sullivan', 'liam.sullivan@portfolio.com', CAST('2025-06-25' AS DATE)),
        ('Noah Williams', 'noah.williams@portfolio.com', CAST('2025-07-14' AS DATE)),
        ('Sophia Martinez', 'sophia.martinez@portfolio.com', CAST('2025-08-19' AS DATE)),
        ('Ethan Brown', 'ethan.brown@portfolio.com', CAST('2025-09-05' AS DATE)),
        ('Mia Johnson', 'mia.johnson@portfolio.com', CAST('2025-10-11' AS DATE))
) AS source(investor_name, email, created_date)
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.investors AS existing
    WHERE existing.email = source.email
);
GO

DROP TABLE IF EXISTS #nyse_seed_companies;
SELECT source.* INTO #nyse_seed_companies
FROM (
    VALUES
        ('AAPL', 'Apple Inc.', 'Technology', 'Consumer Electronics', 'California', 'United States'),
        ('MSFT', 'Microsoft Corporation', 'Technology', 'Software', 'Washington', 'United States'),
        ('NVDA', 'NVIDIA Corporation', 'Technology', 'Semiconductors', 'California', 'United States'),
        ('JNJ', 'Johnson & Johnson', 'Healthcare', 'Drug Manufacturers', 'New Jersey', 'United States'),
        ('PFE', 'Pfizer Inc.', 'Healthcare', 'Drug Manufacturers', 'New York', 'United States'),
        ('JPM', 'JPMorgan Chase & Co.', 'Financial Services', 'Banks', 'New York', 'United States'),
        ('GS', 'Goldman Sachs Group', 'Financial Services', 'Capital Markets', 'New York', 'United States'),
        ('V', 'Visa Inc.', 'Financial Services', 'Credit Services', 'California', 'United States'),
        ('AMZN', 'Amazon.com Inc.', 'Consumer Cyclical', 'Internet Retail', 'Washington', 'United States'),
        ('DIS', 'Walt Disney Company', 'Communication Services', 'Entertainment', 'California', 'United States'),
        ('XOM', 'Exxon Mobil Corporation', 'Energy', 'Oil and Gas', 'Texas', 'United States'),
        ('CVX', 'Chevron Corporation', 'Energy', 'Oil and Gas', 'California', 'United States')
) AS source (
    ticker,
    company_name,
    sector_name,
    industry,
    location_state,
    location_country
);

INSERT INTO dbo.companies (
    sector_id,
    company_name,
    ticker,
    industry,
    location_state,
    location_country
)
SELECT
    sectors.sector_id,
    source.company_name,
    source.ticker,
    source.industry,
    source.location_state,
    source.location_country
FROM #nyse_seed_companies AS source
JOIN dbo.sectors AS sectors
    ON sectors.sector_name = source.sector_name
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.companies AS existing
    WHERE existing.ticker = source.ticker
);
GO

DROP TABLE IF EXISTS #nyse_seed_portfolios;
SELECT source.* INTO #nyse_seed_portfolios
FROM (
    VALUES
        ('ava.morgan@portfolio.com', 'Retirement Portfolio', CAST('2025-01-15' AS DATE), 'Active'),
        ('ava.morgan@portfolio.com', 'Growth Portfolio', CAST('2025-02-01' AS DATE), 'Active'),
        ('marcus.chen@portfolio.com', 'Long-Term Portfolio', CAST('2025-02-20' AS DATE), 'Active'),
        ('priya.kapoor@portfolio.com', 'Income Portfolio', CAST('2025-03-25' AS DATE), 'Active'),
        ('diego.herrera@portfolio.com', 'Technology Portfolio', CAST('2025-04-15' AS DATE), 'Active'),
        ('hannah.olsen@portfolio.com', 'Retirement Portfolio', CAST('2025-05-10' AS DATE), 'Active'),
        ('liam.sullivan@portfolio.com', 'Growth Portfolio', CAST('2025-06-28' AS DATE), 'Active'),
        ('noah.williams@portfolio.com', 'Balanced Portfolio', CAST('2025-07-18' AS DATE), 'Active'),
        ('sophia.martinez@portfolio.com', 'Dividend Portfolio', CAST('2025-08-22' AS DATE), 'Active'),
        ('ethan.brown@portfolio.com', 'Energy Portfolio', CAST('2025-09-08' AS DATE), 'Active'),
        ('mia.johnson@portfolio.com', 'Starter Portfolio', CAST('2025-10-14' AS DATE), 'Active'),
        ('mia.johnson@portfolio.com', 'Previous Portfolio', CAST('2025-11-01' AS DATE), 'Closed')
) AS source (
    investor_email,
    portfolio_name,
    created_date,
    portfolio_status
);

INSERT INTO dbo.portfolios (
    investor_id,
    portfolio_name,
    created_date,
    portfolio_status
)
SELECT
    investors.investor_id,
    source.portfolio_name,
    source.created_date,
    source.portfolio_status
FROM #nyse_seed_portfolios AS source
JOIN dbo.investors AS investors
    ON investors.email = source.investor_email
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.portfolios AS existing
    WHERE existing.investor_id = investors.investor_id
      AND existing.portfolio_name = source.portfolio_name
);
GO

-- Prices are simulated from the base prices below for October 1 through 30, 2026.
WITH day_numbers AS (
    SELECT 0 AS day_number

    UNION ALL

    SELECT day_number + 1
    FROM day_numbers
    WHERE day_number < 29
),
company_prices AS (
    SELECT *
    FROM (
        VALUES
            ('AAPL', CAST(220.00 AS DECIMAL(12,2))),
            ('MSFT', CAST(410.00 AS DECIMAL(12,2))),
            ('NVDA', CAST(135.00 AS DECIMAL(12,2))),
            ('JNJ', CAST(155.00 AS DECIMAL(12,2))),
            ('PFE', CAST(28.00 AS DECIMAL(12,2))),
            ('JPM', CAST(230.00 AS DECIMAL(12,2))),
            ('GS', CAST(500.00 AS DECIMAL(12,2))),
            ('V', CAST(295.00 AS DECIMAL(12,2))),
            ('AMZN', CAST(185.00 AS DECIMAL(12,2))),
            ('DIS', CAST(95.00 AS DECIMAL(12,2))),
            ('XOM', CAST(115.00 AS DECIMAL(12,2))),
            ('CVX', CAST(160.00 AS DECIMAL(12,2)))
    ) AS prices(ticker, base_price)
)
INSERT INTO dbo.price_history (
    company_id,
    price_date,
    open_price,
    high_price,
    low_price,
    close_price,
    volume
)
SELECT
    companies.company_id,
    DATEADD(DAY, days.day_number, CAST('2026-10-01' AS DATE)),
    calculated.open_price,
    CAST(
        CASE
            WHEN calculated.open_price > calculated.close_price
                THEN calculated.open_price
            ELSE calculated.close_price
        END + 1.25
        AS DECIMAL(12,2)
    ),
    CAST(
        CASE
            WHEN calculated.open_price < calculated.close_price
                THEN calculated.open_price
            ELSE calculated.close_price
        END - 1.10
        AS DECIMAL(12,2)
    ),
    calculated.close_price,
    CAST(
        1000000
        + (companies.company_id * 50000)
        + (days.day_number * 10000)
        AS BIGINT
    )
FROM company_prices AS prices
JOIN dbo.companies AS companies
    ON companies.ticker = prices.ticker
CROSS JOIN day_numbers AS days
CROSS APPLY (
    SELECT
        CAST(
            prices.base_price + ((days.day_number % 7) * 0.50)
            AS DECIMAL(12,2)
        ) AS open_price,

        CAST(
            prices.base_price
            + ((days.day_number % 7) * 0.50)
            + CASE
                WHEN days.day_number % 2 = 0 THEN 0.75
                ELSE -0.35
              END
            AS DECIMAL(12,2)
        ) AS close_price
) AS calculated
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.price_history AS existing
    WHERE existing.company_id = companies.company_id
      AND existing.price_date =
          DATEADD(DAY, days.day_number, CAST('2026-10-01' AS DATE))
)
OPTION (MAXRECURSION 30);
GO

DROP TABLE IF EXISTS #nyse_seed_trades;

-- Rule 1: each portfolio/company pair has at most one seed sale of 1 to 4 shares.
-- Its first buy supplies at least 10 shares; schedule the sale after that buy.
WITH transaction_numbers AS (
    SELECT 1 AS transaction_number
    UNION ALL
    SELECT transaction_number + 1
    FROM transaction_numbers
    WHERE transaction_number < 240
),
seed_portfolios AS (
    SELECT p.portfolio_id, ROW_NUMBER() OVER (ORDER BY p.portfolio_id) AS row_position
    FROM #nyse_seed_portfolios AS seed
    JOIN dbo.investors AS i ON i.email = seed.investor_email
    JOIN dbo.portfolios AS p
        ON p.investor_id = i.investor_id AND p.portfolio_name = seed.portfolio_name
    WHERE seed.portfolio_status = 'Active'
),
seed_companies AS (
    SELECT c.company_id, ROW_NUMBER() OVER (ORDER BY c.company_id) AS row_position
    FROM #nyse_seed_companies AS seed
    JOIN dbo.companies AS c ON c.ticker = seed.ticker
),
draft_schedule AS (
    SELECT n.transaction_number, p.portfolio_id, c.company_id,
           DATEADD(MINUTE, ((n.transaction_number - 1) / 30) * 30,
               DATEADD(DAY, (n.transaction_number - 1) % 30,
                   CAST('2026-10-01T09:30:00' AS DATETIME2(0)))) AS draft_datetime,
           CASE WHEN n.transaction_number <= 180 THEN 'BUY' ELSE 'SELL' END AS transaction_type,
           CASE WHEN n.transaction_number <= 180 THEN 10 + n.transaction_number % 10
                ELSE 1 + n.transaction_number % 4 END AS quantity
    FROM transaction_numbers AS n
    JOIN seed_portfolios AS p ON p.row_position = (n.transaction_number - 1) % 11 + 1
    JOIN seed_companies AS c ON c.row_position = (n.transaction_number - 1) % 12 + 1
),
first_purchases AS (
    SELECT draft.*,
           MIN(CASE WHEN transaction_type = 'BUY' THEN draft_datetime END)
             OVER (PARTITION BY portfolio_id, company_id) AS first_buy
    FROM draft_schedule AS draft
),
final_schedule AS (
    SELECT purchases.*,
           CASE WHEN transaction_type = 'SELL' AND draft_datetime <= first_buy
                THEN DATEADD(MINUTE, 1, first_buy)
                ELSE draft_datetime END AS trade_datetime
    FROM first_purchases AS purchases
)
SELECT s.transaction_number, s.portfolio_id, s.company_id, s.transaction_type, s.quantity,
       s.draft_datetime, old_price.close_price AS draft_price,
       s.trade_datetime, new_price.close_price AS price_per_share
INTO #nyse_seed_trades
FROM final_schedule AS s
JOIN dbo.price_history AS old_price
    ON old_price.company_id = s.company_id AND old_price.price_date = CAST(s.draft_datetime AS DATE)
JOIN dbo.price_history AS new_price
    ON new_price.company_id = s.company_id AND new_price.price_date = CAST(s.trade_datetime AS DATE)
OPTION (MAXRECURSION 240);

SET XACT_ABORT ON;
BEGIN TRANSACTION;
BEGIN TRY
    -- Upgrade matching draft sales in place so references and status history still point to them.
    DECLARE @moved_sales TABLE (
        transaction_id INT PRIMARY KEY,
        old_datetime DATETIME2(0),
        new_datetime DATETIME2(0)
    );

    UPDATE trade
    SET transaction_datetime = seed.trade_datetime,
        price_per_share = seed.price_per_share
    OUTPUT inserted.transaction_id, deleted.transaction_datetime, inserted.transaction_datetime
      INTO @moved_sales
    FROM dbo.transactions AS trade
    JOIN #nyse_seed_trades AS seed
        ON trade.portfolio_id = seed.portfolio_id AND trade.company_id = seed.company_id
       AND trade.transaction_type = seed.transaction_type AND trade.quantity = seed.quantity
       AND trade.transaction_datetime = seed.draft_datetime AND trade.price_per_share = seed.draft_price
    WHERE seed.draft_datetime <> seed.trade_datetime;

    -- Only the synthetic creation time moves with the draft seed sale.
    UPDATE audit
    SET changed_at = moved.new_datetime
    FROM dbo.transaction_audit AS audit
    JOIN @moved_sales AS moved ON moved.transaction_id = audit.transaction_id
    WHERE audit.audit_action = 'CREATED' AND audit.changed_at = moved.old_datetime;

    INSERT INTO dbo.transactions (
        portfolio_id, company_id, transaction_datetime, transaction_type, quantity, price_per_share, status
    )
    SELECT seed.portfolio_id, seed.company_id, seed.trade_datetime, seed.transaction_type,
           seed.quantity, seed.price_per_share, 'Executed'
    FROM #nyse_seed_trades AS seed
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.transactions AS t WITH (UPDLOCK, HOLDLOCK)
        WHERE t.portfolio_id = seed.portfolio_id AND t.company_id = seed.company_id
          AND t.transaction_datetime = seed.trade_datetime AND t.transaction_type = seed.transaction_type
          AND t.quantity = seed.quantity AND t.price_per_share = seed.price_per_share
    )
    ORDER BY seed.transaction_number;

    -- Record the initial Executed status once per seed trade, even if it was later cancelled.
    INSERT INTO dbo.transaction_audit (
        transaction_id, audit_action, old_status, new_status, changed_at
    )
    SELECT t.transaction_id, 'CREATED', NULL, 'Executed', seed.trade_datetime
    FROM #nyse_seed_trades AS seed
    JOIN dbo.transactions AS t
        ON t.portfolio_id = seed.portfolio_id AND t.company_id = seed.company_id
       AND t.transaction_datetime = seed.trade_datetime AND t.transaction_type = seed.transaction_type
       AND t.quantity = seed.quantity AND t.price_per_share = seed.price_per_share
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.transaction_audit AS audit WITH (UPDLOCK, HOLDLOCK)
        WHERE audit.transaction_id = t.transaction_id AND audit.audit_action = 'CREATED'
    );

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

DROP TABLE #nyse_seed_trades;
DROP TABLE #nyse_seed_portfolios;
DROP TABLE #nyse_seed_companies;
GO

SELECT 'sectors' AS table_name, COUNT(*) AS row_count
FROM dbo.sectors

UNION ALL

SELECT 'investors', COUNT(*)
FROM dbo.investors

UNION ALL

SELECT 'companies', COUNT(*)
FROM dbo.companies

UNION ALL

SELECT 'portfolios', COUNT(*)
FROM dbo.portfolios

UNION ALL

SELECT 'price_history', COUNT(*)
FROM dbo.price_history

UNION ALL

SELECT 'transactions', COUNT(*)
FROM dbo.transactions

UNION ALL

SELECT 'transaction_audit', COUNT(*)
FROM dbo.transaction_audit;
GO