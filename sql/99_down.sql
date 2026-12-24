USE master;
GO

IF DB_ID('ist659_nyse_project') IS NOT NULL
BEGIN
    EXEC (N'
        USE ist659_nyse_project;

        /* Drop objects in reverse dependency order. */

        DROP TRIGGER IF EXISTS dbo.trg_transactions_business_rules;

        DROP PROCEDURE IF EXISTS dbo.p_DeleteCancelledTestTrade;
        DROP PROCEDURE IF EXISTS dbo.p_UpdateTransactionStatus;
        DROP PROCEDURE IF EXISTS dbo.p_PlaceTrade;

        DROP VIEW IF EXISTS dbo.vw_TransactionHistory;
        DROP VIEW IF EXISTS dbo.vw_TransactionDetail;
        DROP VIEW IF EXISTS dbo.vw_PortfolioPerformance;
        DROP VIEW IF EXISTS dbo.vw_TransactionList;
        DROP VIEW IF EXISTS dbo.vw_SectorSummary;
        DROP VIEW IF EXISTS dbo.vw_CompanyOptions;
        DROP VIEW IF EXISTS dbo.vw_PortfolioOptions;

        DROP TABLE IF EXISTS dbo.transaction_audit;
        DROP TABLE IF EXISTS dbo.transactions;
        DROP TABLE IF EXISTS dbo.price_history;
        DROP TABLE IF EXISTS dbo.companies;
        DROP TABLE IF EXISTS dbo.portfolios;
        DROP TABLE IF EXISTS dbo.sectors;
        DROP TABLE IF EXISTS dbo.investors;
    ');
END;
GO