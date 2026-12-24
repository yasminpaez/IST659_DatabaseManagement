NYSE Portfolio Tracker (Group 2). Database: ist659_nyse_project, created by 01_up.sql.

Prerequisites: SQL Server 2016 or later (tested on 2019; works in the learn-databases container),
VS Code with the MSSQL extension, and a web browser.
Run order: open the sql folder, select all in a file and press Ctrl+Shift+E to run it, top to bottom.

  1. 01_up.sql           database and 7 tables
  2. 02_load_data.sql    the data (check: 10 investors, 12 portfolios, 360 daily prices,
                         240 trades, one CREATED audit row per trade)
  3. 03_data_logic.sql   7 views, 3 procedures, 1 trigger
  4. 04_demo_write.sql   places and cancels a trade, then tests an oversized sale (expected 				 error 51007).
                         It also deletes a cancelled test trade and shows the row count changing from 1 to 0.
  05_Check_Feedback.sql  read-only check; before step 4 it shows 60 sales, 0 uncovered sales
  99_down.sql            removes our objects in reverse dependency order; keeps the empty database


To open the shell: extract the ZIP and open app/NYSE_Portfolio_Tracker.html in a browser.
The page shows saved data and does not connect to the database. Each write button prepares
an EXEC command; run it in VS Code. sql/06_Export_Website.sql exports the data for all six screens;
paste its result into <script id="snapshot"> in the HTML file.

  Browse trades          dbo.vw_TransactionList
  Inspect a trade        dbo.vw_TransactionDetail, writes through dbo.p_UpdateTransactionStatus
  Place a trade          dbo.vw_PortfolioOptions, dbo.vw_CompanyOptions, writes through dbo.p_PlaceTrade
  Compare sectors        dbo.vw_SectorSummary
  Review trade history   dbo.vw_TransactionHistory
  View holdings          dbo.vw_PortfolioPerformance

Sample accounts: None. The scripts create no logins or users.

Known limitations:
  - The page does not refresh itself. Its saved data was exported after 04 ran once,
    so it shows the cancelled demo trade TX-000241.
  - The website can prepare a cancellation. In SQL, p_DeleteCancelledTestTrade can delete only a cancelled trade marked as a test. Only trades have write procedures.
  - Prices are generated sample data, not real NYSE prices.
  - 04 reuses an existing 7-share AAPL buy in portfolio 1 if one exists.
