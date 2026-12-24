USE ist659_nyse_project;
GO

-- Browse trades uses the required portfolio and company links (Rule 5) to show each trade with its owner and ticker.
CREATE OR ALTER VIEW dbo.vw_TransactionList
AS
SELECT
    transactions.transaction_ref,
    investors.investor_name,
    portfolios.portfolio_name,
    companies.ticker,
    companies.company_name,
    transactions.transaction_type,
    transactions.quantity,
    transactions.price_per_share,

    CAST(
        transactions.quantity * transactions.price_per_share
        AS DECIMAL(14,2)
    ) AS transaction_value,

    transactions.status,
    CAST(transactions.transaction_datetime AS DATE) AS transaction_date,
    transactions.transaction_datetime

FROM dbo.transactions AS transactions

JOIN dbo.portfolios AS portfolios
    ON portfolios.portfolio_id = transactions.portfolio_id

JOIN dbo.investors AS investors
    ON investors.investor_id = portfolios.investor_id

JOIN dbo.companies AS companies
    ON companies.company_id = transactions.company_id;
GO

-- View holdings shows current shares_held as executed buys minus executed sells. The trigger checks that balance at each sale (Rule 1).
CREATE OR ALTER VIEW dbo.vw_PortfolioPerformance
AS
WITH position_totals AS (
    SELECT
        transactions.portfolio_id,
        transactions.company_id,

        SUM(
            CASE
                WHEN transactions.transaction_type = 'BUY'
                    THEN transactions.quantity
                ELSE -transactions.quantity
            END
        ) AS shares_held,

        SUM(
            CASE
                WHEN transactions.transaction_type = 'BUY'
                    THEN transactions.quantity
                ELSE 0
            END
        ) AS shares_purchased,

        SUM(
            CASE
                WHEN transactions.transaction_type = 'BUY'
                    THEN transactions.quantity
                         * transactions.price_per_share
                ELSE 0
            END
        ) AS total_purchase_cost

    FROM dbo.transactions AS transactions
    WHERE transactions.status = 'Executed'
    GROUP BY
        transactions.portfolio_id,
        transactions.company_id
)
SELECT
    portfolios.portfolio_id,
    portfolios.portfolio_name,
    investors.investor_name,
    companies.ticker,
    companies.company_name,
    totals.shares_held,

    CAST(
        totals.total_purchase_cost
        / NULLIF(totals.shares_purchased, 0)
        AS DECIMAL(12,2)
    ) AS average_purchase_price,

    latest_price.close_price AS latest_price,

    CAST(
        totals.shares_held * latest_price.close_price
        AS DECIMAL(14,2)
    ) AS market_value,

    CAST(
        totals.shares_held
        * (
            latest_price.close_price
            - (
                totals.total_purchase_cost
                / NULLIF(totals.shares_purchased, 0)
              )
          )
        AS DECIMAL(14,2)
    ) AS unrealized_gain_loss

FROM position_totals AS totals

JOIN dbo.portfolios AS portfolios
    ON portfolios.portfolio_id = totals.portfolio_id

JOIN dbo.investors AS investors
    ON investors.investor_id = portfolios.investor_id

JOIN dbo.companies AS companies
    ON companies.company_id = totals.company_id

OUTER APPLY (
    SELECT TOP (1)
        history.close_price
    FROM dbo.price_history AS history
    WHERE history.company_id = totals.company_id
    ORDER BY history.price_date DESC
) AS latest_price

WHERE totals.shares_held > 0;
GO

-- Compare sectors adds the value of executed buys and sells to total_transaction_value for each sector.
CREATE OR ALTER VIEW dbo.vw_SectorSummary
AS
SELECT
    sectors.sector_name,

    COUNT(transactions.transaction_id) AS transaction_count,

    COUNT(DISTINCT companies.company_id) AS company_count,

    CAST(
        COALESCE(
            SUM(
                transactions.quantity
                * transactions.price_per_share
            ),
            0
        )
        AS DECIMAL(16,2)
    ) AS total_transaction_value,

    CAST(
        COALESCE(
            AVG(
                transactions.quantity
                * transactions.price_per_share
            ),
            0
        )
        AS DECIMAL(14,2)
    ) AS average_transaction_value

FROM dbo.sectors AS sectors

LEFT JOIN dbo.companies AS companies
    ON companies.sector_id = sectors.sector_id

LEFT JOIN dbo.transactions AS transactions
    ON transactions.company_id = companies.company_id
   AND transactions.status = 'Executed'

GROUP BY sectors.sector_name;
GO

-- Place a trade lists each ticker and its latest closing price from price_history (one price per company per date, Rule 6).
CREATE OR ALTER VIEW dbo.vw_CompanyOptions
AS
SELECT
    companies.company_id,
    companies.ticker,
    companies.company_name,
    sectors.sector_name,
    latest_price.close_price AS latest_price,
    latest_price.price_date,

    companies.ticker
        + ' - '
        + companies.company_name AS company_label

FROM dbo.companies AS companies

JOIN dbo.sectors AS sectors
    ON sectors.sector_id = companies.sector_id

OUTER APPLY (
    SELECT TOP (1)
        history.close_price,
        history.price_date
    FROM dbo.price_history AS history
    WHERE history.company_id = companies.company_id
    ORDER BY history.price_date DESC
) AS latest_price;
GO

-- Review trade history shows when each trade was created and how its status changed (Fact 25).
CREATE OR ALTER VIEW dbo.vw_TransactionHistory
AS
SELECT
    audit.audit_id,
    transactions.transaction_ref,
    investors.investor_name,
    portfolios.portfolio_name,
    companies.ticker,
    transactions.transaction_type,
    transactions.quantity,
    audit.audit_action,
    audit.old_status,
    audit.new_status,
    audit.changed_at,
    audit.changed_by

FROM dbo.transaction_audit AS audit

JOIN dbo.transactions AS transactions
    ON transactions.transaction_id = audit.transaction_id

JOIN dbo.portfolios AS portfolios
    ON portfolios.portfolio_id = transactions.portfolio_id

JOIN dbo.investors AS investors
    ON investors.investor_id = portfolios.investor_id

JOIN dbo.companies AS companies
    ON companies.company_id = transactions.company_id;
GO

-- Place a trade validates the portfolio, company, type, quantity and available shares before writing (Rules 1-5).
-- New trades require an active portfolio. Execution uses the latest recorded close and writes a CREATED audit entry.
CREATE OR ALTER PROCEDURE dbo.p_PlaceTrade
    @portfolio_id INT,
    @ticker VARCHAR(20),
    @transaction_type VARCHAR(4),
    @quantity INT,
    @is_test BIT = 0,
    @new_transaction_ref VARCHAR(20) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @company_id INT;
    DECLARE @portfolio_status VARCHAR(10);
    DECLARE @price_per_share DECIMAL(12,2);
    DECLARE @shares_held BIGINT;
    DECLARE @trade_time DATETIME2(0);
    DECLARE @transaction_id INT;

    SET @ticker = UPPER(@ticker);
    SET @transaction_type = UPPER(@transaction_type);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT
            @portfolio_status = portfolio_status
        FROM dbo.portfolios WITH (UPDLOCK, HOLDLOCK)
        WHERE portfolio_id = @portfolio_id;

        IF @portfolio_status IS NULL
            THROW 51001, 'The portfolio does not exist.', 1;

        IF @portfolio_status <> 'Active'
            THROW 51002, 'Trades cannot be placed in a closed portfolio.', 1;

        SELECT
            @company_id = company_id
        FROM dbo.companies
        WHERE ticker = @ticker;

        IF @company_id IS NULL
            THROW 51003, 'The company ticker does not exist.', 1;

        IF @transaction_type IS NULL OR @transaction_type NOT IN ('BUY', 'SELL')
            THROW 51004, 'Transaction type must be BUY or SELL.', 1;

        IF @quantity IS NULL OR @quantity <= 0
            THROW 51005, 'Quantity must be greater than zero.', 1;

        SELECT TOP (1)
            @price_per_share = close_price
        FROM dbo.price_history
        WHERE company_id = @company_id
        ORDER BY price_date DESC;

        IF @price_per_share IS NULL
            THROW 51006, 'No price history exists for this company.', 1;

        SET @trade_time = SYSDATETIME();

        IF @transaction_type = 'SELL'
        BEGIN
            SELECT
                @shares_held = COALESCE(
                    SUM(
                        CAST(CASE WHEN transaction_type = 'BUY' THEN quantity ELSE -quantity END AS BIGINT)
                    ),
                    0
                )
            FROM dbo.transactions WITH (UPDLOCK, HOLDLOCK)
            WHERE portfolio_id = @portfolio_id
              AND company_id = @company_id
              AND status = 'Executed'
              AND transaction_datetime <= @trade_time;

            IF @quantity > @shares_held
                THROW 51007, 'The portfolio does not hold enough shares for this sale.', 1;
        END;

                INSERT INTO dbo.transactions (
            portfolio_id,
            company_id,
            transaction_datetime,
            transaction_type,
            quantity,
            price_per_share,
            status,
            is_test
        )
        VALUES (
            @portfolio_id,
            @company_id,
            @trade_time,
            @transaction_type,
            @quantity,
            @price_per_share,
            'Executed',
            @is_test
        );

        SET @transaction_id = CAST(SCOPE_IDENTITY() AS INT);

        SELECT @new_transaction_ref = transaction_ref
        FROM dbo.transactions
        WHERE transaction_id = @transaction_id;

        INSERT INTO dbo.transaction_audit (
            transaction_id,
            audit_action,
            old_status,
            new_status
        )
        VALUES (
            @transaction_id,
            'CREATED',
            NULL,
            'Executed'
        );

        COMMIT TRANSACTION;

        SELECT
            transaction_ref,
            transaction_type,
            quantity,
            price_per_share,
            status,
            transaction_datetime
        FROM dbo.transactions
        WHERE transaction_id = @transaction_id;
    END TRY

    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

-- Reject a change if shares would fall below zero at any sale (Rule 1). This includes backdated sales and cancelled buys.
-- The trigger also blocks direct trades in closed portfolios and records status changes (Fact 25).
CREATE OR ALTER TRIGGER dbo.trg_transactions_business_rules
ON dbo.transactions
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF ROWCOUNT_BIG() = 0 RETURN;
    SET NOCOUNT ON;

    -- Closing a portfolio leaves its history intact. Its existing trades may still be cancelled.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.portfolios AS p WITH (HOLDLOCK)
            ON p.portfolio_id = i.portfolio_id
        LEFT JOIN deleted AS d ON d.transaction_id = i.transaction_id
        WHERE p.portfolio_status = 'Closed'
          AND (d.transaction_id IS NULL
               OR i.portfolio_id <> d.portfolio_id
               OR i.company_id <> d.company_id
               OR i.transaction_type <> d.transaction_type
               OR i.transaction_datetime <> d.transaction_datetime
               OR i.quantity <> d.quantity
               OR i.price_per_share <> d.price_per_share
               OR (d.status = 'Cancelled' AND i.status = 'Executed'))
    )
        THROW 51021, 'New or revised trades cannot be placed in a closed portfolio.', 1;

    -- A trade can move between positions. Check both its old and new histories.
    -- Hold the affected trade ranges until commit so competing writes cannot spend the same shares.
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT SUM(CAST(CASE WHEN t.transaction_type = 'BUY'
                                 THEN t.quantity ELSE -t.quantity END AS BIGINT)) OVER (
                       PARTITION BY t.portfolio_id, t.company_id
                       ORDER BY t.transaction_datetime, t.transaction_id
                       ROWS UNBOUNDED PRECEDING
                   ) AS shares_after_trade
            FROM dbo.transactions AS t WITH (UPDLOCK, HOLDLOCK)
            JOIN (
                SELECT portfolio_id, company_id FROM inserted
                UNION
                SELECT portfolio_id, company_id FROM deleted
            ) AS affected
              ON affected.portfolio_id = t.portfolio_id
             AND affected.company_id = t.company_id
            WHERE t.status = 'Executed'
        ) AS history
        WHERE history.shares_after_trade < 0
    )
        THROW 51020, 'This change would leave a portfolio short of shares at the time of a sale.', 1;

    INSERT INTO dbo.transaction_audit (
        transaction_id,
        audit_action,
        old_status,
        new_status
    )
    SELECT
        inserted_rows.transaction_id,
        'STATUS_CHANGED',
        deleted_rows.status,
        inserted_rows.status
    FROM inserted AS inserted_rows
    JOIN deleted AS deleted_rows
        ON deleted_rows.transaction_id =
           inserted_rows.transaction_id
    WHERE inserted_rows.status <> deleted_rows.status;
END;
GO

-- Only an Executed trade may be cancelled. The transaction trigger checks affected holdings (Rule 1)
-- and records the successful status change in the audit table.
CREATE OR ALTER PROCEDURE dbo.p_UpdateTransactionStatus
    @transaction_ref VARCHAR(20),
    @new_status VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @transaction_id INT;
    DECLARE @current_status VARCHAR(20);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT
            @transaction_id = transaction_id,
            @current_status = status
        FROM dbo.transactions WITH (UPDLOCK, HOLDLOCK)
        WHERE transaction_ref = @transaction_ref;

        IF @transaction_id IS NULL
            THROW 51030, 'The transaction reference does not exist.', 1;

        IF @new_status IS NULL OR @new_status <> 'Cancelled'
            THROW 51031, 'The only allowed status update is Cancelled.', 1;

        IF @current_status <> 'Executed'
            THROW 51032, 'Only an executed transaction can be cancelled.', 1;

        UPDATE dbo.transactions
        SET status = @new_status
        WHERE transaction_id = @transaction_id;
        COMMIT TRANSACTION;

        SELECT
            transaction_ref,
            transaction_type,
            quantity,
            price_per_share,
            status,
            transaction_datetime
        FROM dbo.transactions
        WHERE transaction_id = @transaction_id;
    END TRY

    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

-- Inspect a trade uses its unique transaction reference to show the required portfolio and company (Rule 5).
CREATE OR ALTER VIEW dbo.vw_TransactionDetail
AS
SELECT
    transactions.transaction_ref,
    transactions.transaction_datetime,
    transactions.transaction_type,
    transactions.quantity,
    transactions.price_per_share,

    CAST(
        transactions.quantity * transactions.price_per_share
        AS DECIMAL(14,2)
    ) AS transaction_value,

    transactions.status,
    portfolios.portfolio_id,
    portfolios.portfolio_name,
    investors.investor_name,
    investors.email,
    companies.ticker,
    companies.company_name,
    companies.industry,
    sectors.sector_name

FROM dbo.transactions AS transactions

JOIN dbo.portfolios AS portfolios
    ON portfolios.portfolio_id = transactions.portfolio_id

JOIN dbo.investors AS investors
    ON investors.investor_id = portfolios.investor_id

JOIN dbo.companies AS companies
    ON companies.company_id = transactions.company_id

JOIN dbo.sectors AS sectors
    ON sectors.sector_id = companies.sector_id;
GO

-- Place a trade offers only Active portfolios. The procedure and trigger enforce this restriction on writes.
CREATE OR ALTER VIEW dbo.vw_PortfolioOptions
AS
SELECT
    portfolios.portfolio_id,
    portfolios.portfolio_name,
    investors.investor_name,
    portfolios.portfolio_status,

    CAST(portfolios.portfolio_id AS VARCHAR(10))
        + ' - '
        + investors.investor_name
        + ' - '
        + portfolios.portfolio_name AS portfolio_label

FROM dbo.portfolios AS portfolios

JOIN dbo.investors AS investors
    ON investors.investor_id = portfolios.investor_id

WHERE portfolios.portfolio_status = 'Active';
GO
-- Delete only cancelled practice trades.
CREATE OR ALTER PROCEDURE dbo.p_DeleteCancelledTestTrade
    @transaction_ref VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @id INT;

        SELECT @id = transaction_id
        FROM dbo.transactions WITH (UPDLOCK, HOLDLOCK)
        WHERE transaction_ref = @transaction_ref
          AND is_test = 1
          AND status = 'Cancelled';

        IF @id IS NULL
            THROW 51040, 'Only a cancelled practice trade can be deleted.', 1;

        -- The audit rows reference this trade.
        DELETE FROM dbo.transaction_audit
        WHERE transaction_id = @id;

        DELETE FROM dbo.transactions
        WHERE transaction_id = @id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

SELECT
    'VIEW' AS object_type,
    name AS object_name
FROM sys.views
WHERE name LIKE 'vw_%'

UNION ALL

SELECT
    'PROCEDURE',
    name
FROM sys.procedures
WHERE name LIKE 'p_%'

UNION ALL

SELECT
    'TRIGGER',
    name
FROM sys.triggers
WHERE name LIKE 'trg_%'

ORDER BY object_type, object_name;
GO