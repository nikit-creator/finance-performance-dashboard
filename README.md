# finance-performance-dashboard
An Azure SQL and Power BI dashboard for a fictional company.
## Business problem
Management needs to know: Are we profitable? Are we meeting budget? Where are we falling short? Have we grown since last year?

## Tools
Azure SQL Database · Azure Data Factory · SQL · Power BI · DAX

## How it works
Azure Data Factory (every 15 minutes) → stored procedure → Azure SQL Database → Power BI (DirectQuery)

## What I did
1. **Set up the database:** ran `sql/setup.sql` to create the tables, stored procedure, view and two years of history.
2. **Automated the data load:** built an Azure Data Factory pipeline that runs `dbo.LoadTransactions`, with a 15-minute schedule trigger.
3. **Connected Power BI:** loaded the `vFinance` view using DirectQuery.
4. **Created measures:** added 13 DAX measures for revenue, costs, profit, margins, budget variance and year-over-year growth.
5. **Built the report:** slicers for month and region, KPI cards, a revenue vs budget line chart, a net profit variance waterfall and an account matrix.

## Results (snapshot of simulated data)
| Metric | Value |
|---|---|
| Revenue | 58.11M |
| Net profit | 15.86M |
| Net margin | 27.3% |
| Revenue vs budget | +0.04% |
| Revenue year-over-year | +8.84% |

Values change as new data loads.



## Steps
1. Create an Azure SQL Database and run `sql/setup.sql`.
2. In Azure Data Factory, create a pipeline with a Stored procedure activity for `dbo.LoadTransactions`, add a schedule trigger and publish.
3. Add your IP address to the SQL server firewall.
4. Open the `.pbix` file and change the data source to your server and database. To build it from scratch, use `powerbi/measures.dax`.

Stop the trigger when not in use to limit Azure costs. Never commit passwords.
