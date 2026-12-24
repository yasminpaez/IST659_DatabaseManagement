-- Run after the team's setup, load and data logic scripts.
-- Copy the website_snapshot cell into the HTML script element with id="snapshot".
USE ist659_nyse_project;
GO

SELECT REPLACE((
    SELECT
        (SELECT TOP (6) transaction_ref, investor_name, ticker, transaction_type,
                transaction_value, status, transaction_date
         FROM dbo.vw_TransactionList
         ORDER BY transaction_datetime DESC, transaction_ref DESC
         FOR JSON PATH) AS list,
        (SELECT TOP (6) transaction_ref, investor_name, portfolio_id, portfolio_name,
                company_name, ticker, sector_name, transaction_type, quantity,
                price_per_share, transaction_value, status, transaction_datetime
         FROM dbo.vw_TransactionDetail
         ORDER BY transaction_datetime DESC, transaction_ref DESC
         FOR JSON PATH) AS detail,
        (SELECT sector_name, transaction_count, company_count,
                total_transaction_value, average_transaction_value
         FROM dbo.vw_SectorSummary
         ORDER BY transaction_count DESC, sector_name
         FOR JSON PATH) AS sectors,
        (SELECT TOP (12) transaction_ref, investor_name, ticker, transaction_type, quantity,
                audit_action, old_status, new_status, changed_at
         FROM dbo.vw_TransactionHistory
         ORDER BY changed_at DESC, audit_id DESC
         FOR JSON PATH, INCLUDE_NULL_VALUES) AS history,
        (SELECT portfolio_id, portfolio_name, investor_name, ticker, company_name, shares_held,
                average_purchase_price, latest_price, market_value, unrealized_gain_loss
         FROM dbo.vw_PortfolioPerformance
         ORDER BY portfolio_id, ticker
         FOR JSON PATH, INCLUDE_NULL_VALUES) AS performance,
        (SELECT ticker, company_label
         FROM dbo.vw_CompanyOptions ORDER BY ticker
         FOR JSON PATH) AS companies,
        (SELECT portfolio_id, portfolio_label
         FROM dbo.vw_PortfolioOptions ORDER BY portfolio_id
         FOR JSON PATH) AS portfolios
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
), '<', '\u003c') AS website_snapshot;
GO
