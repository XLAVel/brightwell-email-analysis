# Brightwell Coffee: how many emails a week is too many?

An email marketing analysis for a direct-to-consumer coffee company, in SQL, Excel and Power BI.

![Power BI dashboard, overview page](screenshots/1-overview.jpg)

> Brightwell Coffee Roasters is a practice case with a sample dataset. It shows the method, not a real company's results.

**[Read the case study](https://xavierveloso.com/projects/brightwell-email/)** · **[Download the dashboard (.pbix)](Brightwell_Email_Dashboard.pbix)**

## The question

Email is the company's most profitable channel, but unsubscribes are rising and the team sends more every holiday season. The Head of Marketing wants to know which emails work, when to send them, and whether the list is being over-mailed.

## What I found

| Finding | Evidence |
| --- | --- |
| Unsubscribes rose 30% because the list grew, not because the rate did | 12,970 to 16,866 a year; the rate held at 0.27% |
| Crowded weeks drive people away | Weeks with 4+ campaigns had a 129% higher unsubscribe rate (0.48% vs 0.21%) |
| It is the volume, not the content | The same Tuesday newsletter loses 3.9 times as many people in 5+ campaign weeks as in 1-2 campaign weeks |
| The best email for opens is not the best for revenue | Personalized lines win opens (37.6%); discount offers win revenue ($0.169 per email) |
| Lapsed subscribers cost more than they return | Re-engagement emails: 1.5% of revenue, 9.0% of unsubscribes |

## What I recommended

1. **Cap the calendar at 3 campaigns a week, and plan for 2.** Over two years, 19 sends went over that cap. They earned $31,227 (4.9% of revenue). Moving them to quieter weeks would have avoided about 4,500 unsubscribes (15%).
2. **Match the subject line to the goal.** Discount offers for revenue, personalized lines for newsletters.
3. **Send to warm audiences, Tuesday to Thursday, 9 to 10 AM.**

![Power BI dashboard, sending limit page](screenshots/3-sending-limit.jpg)

## How it was built

- **Data cleaning (Power Query and SQL):** removed 8 duplicate campaigns, standardized 5 audience labels, and set aside 6 campaigns with more opens than emails delivered.
- **Analysis (SQL and Excel):** KPIs by month, campaign type, subject line, audience, weekday and hour. The two were checked against each other on 609 figures.
- **Like-for-like test:** newsletters go to the same audience on the same weekday every week, so comparing them across quiet and busy weeks separates send volume from content.
- **Dashboard (Power BI):** 3 pages and 23 DAX measures, with a selector that recalculates the trade-off for a cap of 2, 3 or 4 campaigns.

## Limits

- The savings are estimates. They assume a moved campaign earns the same in a quieter week, and only 12 weeks had 4 or more campaigns.
- Three campaigns have no recorded revenue and are left out of revenue per email. The cap analysis estimates them from conversions and average order value.
- The data has revenue but no margin, so the cost of discounts is not measured.

## Files

| Path | Contents |
| --- | --- |
| `Brightwell_Email_Dashboard.pbix` | The dashboard, with data. Open in Power BI Desktop |
| `powerbi/Campaigns.tmdl` | The data model as readable text: Power Query cleaning steps and all 23 DAX measures |
| `powerbi/Brightwell_PowerBI_Project.zip` | The full report as a Power BI project (TMDL and PBIR) |
| `sql/` | Cleaning views and every query (SQLite) |
| `excel/` | Workbook with live formulas, including the weekly cap model |
| `report/` | One-page summary for the Head of Marketing |
| `data/` | Raw campaign data, as received |

To open the project version, unzip it, open `Brightwell Email Dashboard.pbip` in Power BI Desktop and select **Refresh now**.

## Author

Xavier Lancelot Veloso · [Portfolio](https://xavierveloso.com) · [LinkedIn](https://www.linkedin.com/in/xavierveloso/)
