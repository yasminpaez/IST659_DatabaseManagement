use master;
GO

IF DB_ID('ist659_nyse_project') IS NULL
BEGIN 
    CREATE DATABASE ist659_nyse_project;
END;
GO

USE ist659_nyse_project;
GO


-- Investor identity: each investor has one ID and a unique email.
IF OBJECT_ID('dbo.investors', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.investors (
        investor_id   INT IDENTITY(1,1) NOT NULL,
        investor_name VARCHAR(100) NOT NULL,
        email         VARCHAR(150) NOT NULL,
        created_date  DATE NOT NULL
            CONSTRAINT df_investors_created_date
            DEFAULT CAST(GETDATE() AS DATE),

        CONSTRAINT pk_investors
            PRIMARY KEY (investor_id),

        CONSTRAINT uq_investors_email
            UNIQUE (email)
    );
END;
GO

-- Sector classification: each sector name identifies a single sector.
IF OBJECT_ID('dbo.sectors', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.sectors (
        sector_id   INT IDENTITY(1,1) NOT NULL,
        sector_name VARCHAR(100) NOT NULL,

        CONSTRAINT pk_sectors
            PRIMARY KEY (sector_id),

        CONSTRAINT uq_sectors_sector_name
            UNIQUE (sector_name)
    );
END;
GO

-- Ownership and Rule 7: each portfolio belongs to one investor and has Active or Closed status.
IF OBJECT_ID('dbo.portfolios', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.portfolios (
        portfolio_id     INT IDENTITY(1,1) NOT NULL,
        investor_id      INT NOT NULL,
        portfolio_name   VARCHAR(100) NOT NULL,
        created_date     DATE NOT NULL
            CONSTRAINT df_portfolios_created_date
            DEFAULT CAST(GETDATE() AS DATE),
        -- Only Active portfolios can accept new trades.
        portfolio_status VARCHAR(10) NOT NULL
            CONSTRAINT df_portfolios_status
            DEFAULT 'Active',

        CONSTRAINT pk_portfolios
            PRIMARY KEY (portfolio_id),

        CONSTRAINT fk_portfolios_investors
            FOREIGN KEY (investor_id)
            REFERENCES dbo.investors(investor_id),

        CONSTRAINT ck_portfolios_status
            CHECK (portfolio_status IN ('Active', 'Closed'))
    );
END;
GO

-- Company identity: each ticker is unique and belongs to one sector.
IF OBJECT_ID('dbo.companies', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.companies (
        company_id       INT IDENTITY(1,1) NOT NULL,
        sector_id        INT NOT NULL,
        company_name     VARCHAR(200) NOT NULL,
        ticker           VARCHAR(20) NOT NULL,
        industry         VARCHAR(100) NULL,
        location_state   VARCHAR(100) NULL,
        location_country VARCHAR(100) NULL,

        CONSTRAINT pk_companies
            PRIMARY KEY (company_id),

        CONSTRAINT uq_companies_ticker
            UNIQUE (ticker),

        CONSTRAINT fk_companies_sectors
            FOREIGN KEY (sector_id)
            REFERENCES dbo.sectors(sector_id)
    );
END;
GO

-- Rule 6: one closing-price record per company per day. Prices and volume must be positive; open and close must be within the daily range.
IF OBJECT_ID('dbo.price_history', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.price_history (
        company_id INT NOT NULL,
        price_date DATE NOT NULL,
        open_price DECIMAL(12,2) NOT NULL,
        high_price DECIMAL(12,2) NOT NULL,
        low_price  DECIMAL(12,2) NOT NULL,
        close_price DECIMAL(12,2) NOT NULL,
        volume BIGINT NOT NULL,

        CONSTRAINT pk_price_history
            PRIMARY KEY (company_id, price_date),

        CONSTRAINT fk_price_history_companies
            FOREIGN KEY (company_id)
            REFERENCES dbo.companies(company_id),

        CONSTRAINT ck_price_history_positive_prices
            CHECK (
                open_price > 0
                AND high_price > 0
                AND low_price > 0
                AND close_price > 0
            ),

        CONSTRAINT ck_price_history_price_range
            CHECK (
                high_price >= low_price
                AND high_price >= open_price
                AND high_price >= close_price
                AND low_price <= open_price
                AND low_price <= close_price
            ),

        CONSTRAINT ck_price_history_volume
            CHECK (volume > 0)
    );
END;
GO

-- Rules 2-5: each trade has a valid type, positive quantity and price, and an existing portfolio and company.
IF OBJECT_ID('dbo.transactions', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.transactions (
        transaction_id INT IDENTITY(1,1) NOT NULL,  -- Each trade gets its own ID, even for the same portfolio and company.

        transaction_ref AS (
            'TX-' + RIGHT(
                '000000' + CAST(transaction_id AS VARCHAR(10)),
                6
            )
        ) PERSISTED,

        portfolio_id INT NOT NULL,
        company_id INT NOT NULL,
        -- Use the trade time to check holdings. If times match, the lower transaction_id comes first.
        transaction_datetime DATETIME2(0) NOT NULL
            CONSTRAINT df_transactions_datetime
            DEFAULT SYSDATETIME(),
        transaction_type VARCHAR(4) NOT NULL,
        quantity INT NOT NULL,
        price_per_share DECIMAL(12,2) NOT NULL,
        -- Only Executed trades count toward shares held.
        status VARCHAR(20) NOT NULL
            CONSTRAINT df_transactions_status
            DEFAULT 'Executed',

        CONSTRAINT pk_transactions
            PRIMARY KEY (transaction_id),

        CONSTRAINT uq_transactions_ref
            UNIQUE (transaction_ref),

        CONSTRAINT fk_transactions_portfolios
            FOREIGN KEY (portfolio_id)
            REFERENCES dbo.portfolios(portfolio_id),

        CONSTRAINT fk_transactions_companies
            FOREIGN KEY (company_id)
            REFERENCES dbo.companies(company_id),

        CONSTRAINT ck_transactions_type
            CHECK (transaction_type IN ('BUY', 'SELL')),

        CONSTRAINT ck_transactions_quantity
            CHECK (quantity > 0),

        CONSTRAINT ck_transactions_price
            CHECK (price_per_share > 0),

        CONSTRAINT ck_transactions_status
            CHECK (status IN ('Executed', 'Cancelled'))
    );
END;
GO
-- Mark practice trades.
IF COL_LENGTH('dbo.transactions', 'is_test') IS NULL
BEGIN
    ALTER TABLE dbo.transactions
        ADD is_test BIT NOT NULL
            CONSTRAINT df_transactions_is_test DEFAULT (0) WITH VALUES;
END;
GO

-- Audit history: every event belongs to a trade and records either its creation or a status change. Multiple events may refer to one trade.
IF OBJECT_ID('dbo.transaction_audit', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.transaction_audit (
        audit_id INT IDENTITY(1,1) NOT NULL,
        transaction_id INT NOT NULL,
        audit_action VARCHAR(20) NOT NULL,
        old_status VARCHAR(20) NULL,  -- NULL for CREATED. A status change stores the previous value here.
        new_status VARCHAR(20) NOT NULL,
        changed_at DATETIME2(0) NOT NULL
            CONSTRAINT df_transaction_audit_changed_at
            DEFAULT SYSDATETIME(),
        changed_by NVARCHAR(128) NOT NULL
            CONSTRAINT df_transaction_audit_changed_by
            DEFAULT SUSER_SNAME(),

        CONSTRAINT pk_transaction_audit
            PRIMARY KEY (audit_id),

        CONSTRAINT fk_transaction_audit_transactions
            FOREIGN KEY (transaction_id)
            REFERENCES dbo.transactions(transaction_id),

        CONSTRAINT ck_transaction_audit_action
            CHECK (
                audit_action IN ('CREATED', 'STATUS_CHANGED')
            )
    );
END;
GO

SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables AS t
JOIN sys.schemas AS s
    ON s.schema_id = t.schema_id
WHERE s.name = 'dbo'
ORDER BY t.name;
GO