USE ist659_nyse_project;
GO

-- Create one demo trade and keep its cancellation history.
DECLARE @portfolio_id INT, @ref VARCHAR(20);

BEGIN TRY
    BEGIN TRANSACTION;

    SELECT TOP (1) @portfolio_id = portfolio_id
    FROM dbo.portfolios WITH (UPDLOCK, HOLDLOCK)
    WHERE portfolio_status = 'Active'
    ORDER BY portfolio_id;

    SELECT TOP (1) @ref = t.transaction_ref
    FROM dbo.transactions AS t
    JOIN dbo.companies AS c ON c.company_id = t.company_id
    WHERE t.portfolio_id = @portfolio_id
      AND c.ticker = 'AAPL'
      AND t.transaction_type = 'BUY'
      AND t.quantity = 7
      AND t.is_test = 1
      AND t.status = 'Cancelled'
    ORDER BY t.transaction_id;

    IF @ref IS NULL
    BEGIN
        EXEC dbo.p_PlaceTrade @portfolio_id, 'AAPL', 'BUY', 7,
            @is_test = 1, @new_transaction_ref = @ref OUTPUT;

        EXEC dbo.p_UpdateTransactionStatus @ref, 'Cancelled';
    END;

    SELECT * FROM dbo.vw_TransactionDetail
    WHERE transaction_ref = @ref;

    SELECT * FROM dbo.vw_TransactionHistory
    WHERE transaction_ref = @ref
    ORDER BY changed_at, audit_id;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- An empty portfolio cannot sell one share.
DECLARE @empty_id INT;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.portfolios (investor_id, portfolio_name)
    SELECT TOP (1) investor_id, 'Oversell test'
    FROM dbo.investors
    ORDER BY investor_id;

    SET @empty_id = CONVERT(INT, SCOPE_IDENTITY());

    EXEC dbo.p_PlaceTrade @empty_id, 'AAPL', 'SELL', 1;

    THROW 51100, 'FAIL: the empty portfolio sold a share.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51007 THROW;

    SELECT ERROR_NUMBER() AS expected_error, ERROR_MESSAGE() AS reason;
END CATCH;
GO
-- Test deletion of one cancelled practice trade.
DECLARE @portfolio INT, @ref VARCHAR(20);

SELECT TOP (1) @portfolio = portfolio_id
FROM dbo.portfolios
WHERE portfolio_status = 'Active'
ORDER BY portfolio_id;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.p_PlaceTrade
        @portfolio_id = @portfolio,
        @ticker = 'AAPL',
        @transaction_type = 'BUY',
        @quantity = 1,
        @is_test = 1,
        @new_transaction_ref = @ref OUTPUT;

    EXEC dbo.p_UpdateTransactionStatus
        @transaction_ref = @ref,
        @new_status = 'Cancelled';

    SELECT @ref AS transaction_ref, COUNT(*) AS rows_before_delete
    FROM dbo.transactions
    WHERE transaction_ref = @ref;

    EXEC dbo.p_DeleteCancelledTestTrade
        @transaction_ref = @ref;

    SELECT @ref AS transaction_ref, COUNT(*) AS rows_after_delete
    FROM dbo.transactions
    WHERE transaction_ref = @ref;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
