# NYSE Portfolio Tracker (IST 659 Group 2 Final)

A SQL Server database and a static web page for tracking investors, portfolios, daily prices, and trades on NYSE-listed companies. This is the Group 2 final project for IST 659 (Fall 2026).

## What's in this repo

| Folder | Contents |
|---|---|
| `sql/` | The database scripts, run in numbered order (see below) |
| `app/` | `NYSE_Portfolio_Tracker.html`, a screen mock-up that shows saved data from the database |
| `docs/` | Proposal, models, fact list analysis, screen layouts, team log, and response memo, plus the original project README |
| `media/` | `NYSE Tracker.pptx`, the project presentation |

## Database

- **Database name:** `ist659_nyse_project`
- **Contents:** 7 tables, 7 views, 3 stored procedures, 1 trigger
- **Data:** 10 investors, 12 portfolios, 360 daily prices, 240 trades, and one `CREATED` audit row per trade

### Prerequisites

SQL Server 2016 or later (tested on 2019, and works in the learn-databases container), VS Code with the MSSQL extension, and a web browser.

### Run order

Open each file in VS Code, select all, and press Ctrl+Shift+E, from top to bottom.

| Step | File | What it does |
|---|---|---|
| 1 | `sql/01_up.sql` | Creates the database and 7 tables |
| 2 | `sql/02_load_data.sql` | Loads the data |
| 3 | `sql/03_data_logic.sql` | Creates the views, procedures, and trigger |
| 4 | `sql/04_demo_write.sql` | Places and cancels a trade, then tests an oversized sale (expected error 51007) |
| - | `sql/05_Check_Feedback.sql` | Read-only check; before step 4 it shows 60 sales and 0 uncovered sales |
| - | `sql/06_Export_Website.sql` | Exports the data for all six screens into the web page |
| - | `sql/IST659_Project_SelfCheck.sql` | Self-check script |
| - | `sql/99_down.sql` | Removes the project objects in reverse dependency order and keeps the empty database |

## Web page

Open `app/NYSE_Portfolio_Tracker.html` in a browser. The page shows saved data and does not connect to the database. Each write button prepares an `EXEC` command that you run in VS Code. To refresh the data, run `sql/06_Export_Website.sql` and paste its result into `<script id="snapshot">` in the HTML file.

| Screen | Database object |
|---|---|
| Browse trades | `dbo.vw_TransactionList` |
| Inspect a trade | `dbo.vw_TransactionDetail`, writes through `dbo.p_UpdateTransactionStatus` |
| Place a trade | `dbo.vw_PortfolioOptions`, `dbo.vw_CompanyOptions`, writes through `dbo.p_PlaceTrade` |
| Compare sectors | `dbo.vw_SectorSummary` |
| Review trade history | `dbo.vw_TransactionHistory` |
| View holdings | `dbo.vw_PortfolioPerformance` |

## Notes

The scripts create no logins or users.
