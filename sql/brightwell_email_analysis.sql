-- Brightwell Coffee Roasters: email campaign analysis, 2024-2025
-- Dialect: SQLite 3.28+ (window functions). Import email_campaigns.csv into a
-- table named email_campaigns_raw first, with empty revenue cells as NULL:
--   sqlite3 brightwell.db
--   .mode csv
--   .import email_campaigns.csv email_campaigns_raw
-- (The CLI imports blanks as '' and numbers as text; the CASTs below handle both.)
--
-- Rates are pooled: total numerator / total denominator, so large sends count more.
-- Conversion rate = conversions / clicks. Weeks run Monday to Sunday.

-- =====================================================================
-- 1. DATA CHECKS (raw table)
-- =====================================================================

-- @check_duplicates: campaigns that appear more than once
SELECT campaign_id, COUNT(*) AS copies
FROM email_campaigns_raw
GROUP BY campaign_id
HAVING COUNT(*) > 1
ORDER BY campaign_id;

-- @check_missing_revenue
SELECT DISTINCT campaign_id, campaign_type, subject_line_style, conversions
FROM email_campaigns_raw
WHERE revenue IS NULL OR revenue = '';

-- @check_segment_labels: labels that differ only by case or stray spaces
SELECT '[' || audience_segment || ']' AS raw_label, COUNT(*) AS row_count
FROM email_campaigns_raw
GROUP BY audience_segment
ORDER BY LOWER(TRIM(audience_segment)), row_count DESC;

-- @check_impossible_opens: more unique opens than emails delivered
SELECT DISTINCT campaign_id, emails_delivered, unique_opens
FROM email_campaigns_raw
WHERE CAST(unique_opens AS INTEGER) > CAST(emails_delivered AS INTEGER);

-- =====================================================================
-- 2. CLEAN VIEW
--    * one row per campaign_id
--    * segment labels standardised
--    * impossible opens set to NULL (the rest of the row is kept)
--    * missing revenue left NULL and left out of revenue-per-email
-- =====================================================================
DROP VIEW IF EXISTS campaigns_weekly;
DROP VIEW IF EXISTS campaigns;

CREATE VIEW campaigns AS
WITH ranked AS (
  SELECT r.*, ROW_NUMBER() OVER (PARTITION BY campaign_id ORDER BY send_datetime) AS rn
  FROM email_campaigns_raw r
)
SELECT
  campaign_id,
  send_datetime,
  DATE(send_datetime)                                   AS send_date,
  STRFTIME('%Y', send_datetime)                         AS send_year,
  STRFTIME('%Y-%m', send_datetime)                      AS send_month,
  (CAST(STRFTIME('%w', send_datetime) AS INTEGER)+6)%7+1 AS weekday_no,   -- 1 = Mon
  CAST(STRFTIME('%H', send_datetime) AS INTEGER)        AS send_hour,
  DATE(send_datetime, 'weekday 0', '-6 days')           AS week_start,    -- Monday
  campaign_type,
  subject_line_style,
  CASE LOWER(TRIM(audience_segment))
    WHEN 'all subscribers' THEN 'All Subscribers'
    WHEN 'active buyers'   THEN 'Active Buyers'
    WHEN 'new subscribers' THEN 'New Subscribers'
    WHEN 'lapsed 90+ days' THEN 'Lapsed 90+ Days'
    WHEN 'vip'             THEN 'VIP'
  END                                                   AS segment,
  CAST(emails_sent AS INTEGER)                          AS emails_sent,
  CAST(emails_delivered AS INTEGER)                     AS delivered,
  CASE WHEN CAST(unique_opens AS INTEGER) <= CAST(emails_delivered AS INTEGER)
       THEN CAST(unique_opens AS INTEGER) END           AS opens,
  CAST(unique_clicks AS INTEGER)                        AS clicks,
  CAST(conversions AS INTEGER)                          AS conversions,
  CAST(NULLIF(revenue, '') AS REAL)                     AS revenue,
  CAST(unsubscribes AS INTEGER)                         AS unsubscribes
FROM ranked
WHERE rn = 1;

CREATE VIEW campaigns_weekly AS
SELECT c.*, COUNT(*) OVER (PARTITION BY week_start) AS sends_in_week
FROM campaigns c;

-- =====================================================================
-- 3. OVERALL PERFORMANCE
-- =====================================================================

-- @kpi_overall: overall and by year
SELECT 'All' AS period, COUNT(*) AS sends, SUM(delivered) AS delivered,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  1.0*SUM(CASE WHEN opens IS NOT NULL THEN clicks END)/SUM(opens)           AS ctor,
  1.0*SUM(conversions)/SUM(clicks)                                          AS conversion_rate,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate,
  SUM(unsubscribes) AS unsubscribes, SUM(revenue) AS revenue
FROM campaigns
UNION ALL
SELECT send_year, COUNT(*), SUM(delivered),
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END),
  1.0*SUM(clicks)/SUM(delivered),
  1.0*SUM(CASE WHEN opens IS NOT NULL THEN clicks END)/SUM(opens),
  1.0*SUM(conversions)/SUM(clicks),
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END),
  1.0*SUM(unsubscribes)/SUM(delivered), SUM(unsubscribes), SUM(revenue)
FROM campaigns GROUP BY send_year;

-- @kpi_monthly: by month, with list size from All Subscribers sends
SELECT send_month, COUNT(*) AS sends, SUM(delivered) AS delivered,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  1.0*SUM(CASE WHEN opens IS NOT NULL THEN clicks END)/SUM(opens)           AS ctor,
  1.0*SUM(conversions)/SUM(clicks)                                          AS conversion_rate,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate,
  AVG(CASE WHEN segment='All Subscribers' THEN emails_sent END)             AS avg_list_size
FROM campaigns GROUP BY send_month ORDER BY send_month;

-- =====================================================================
-- 4. WHAT WORKS: one query per cut
-- =====================================================================

-- @kpi_by_type
SELECT campaign_type, COUNT(*) AS sends, SUM(delivered) AS delivered,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  1.0*SUM(CASE WHEN opens IS NOT NULL THEN clicks END)/SUM(opens)           AS ctor,
  1.0*SUM(conversions)/SUM(clicks)                                          AS conversion_rate,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate
FROM campaigns GROUP BY campaign_type ORDER BY revenue_per_email DESC;

-- @kpi_by_style
SELECT subject_line_style, COUNT(*) AS sends, SUM(delivered) AS delivered,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  1.0*SUM(CASE WHEN opens IS NOT NULL THEN clicks END)/SUM(opens)           AS ctor,
  1.0*SUM(conversions)/SUM(clicks)                                          AS conversion_rate,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN conversions END)      AS avg_order_value
FROM campaigns GROUP BY subject_line_style ORDER BY revenue_per_email DESC;

-- @kpi_by_segment
SELECT segment, COUNT(*) AS sends, SUM(delivered) AS delivered,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  1.0*SUM(CASE WHEN opens IS NOT NULL THEN clicks END)/SUM(opens)           AS ctor,
  1.0*SUM(conversions)/SUM(clicks)                                          AS conversion_rate,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate
FROM campaigns GROUP BY segment ORDER BY revenue_per_email DESC;

-- @style_within_type: subject line style within each campaign type, so the
-- style effect is not just a campaign-type effect
SELECT campaign_type, subject_line_style, COUNT(*) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate
FROM campaigns GROUP BY campaign_type, subject_line_style
ORDER BY campaign_type, revenue_per_email DESC;

-- @promo_by_segment: segments compared on the same kind of email
SELECT segment, COUNT(*) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate
FROM campaigns WHERE campaign_type='Promotional'
GROUP BY segment ORDER BY revenue_per_email DESC;

-- =====================================================================
-- 5. TIMING
-- =====================================================================

-- @open_weekday_hour: open rate by weekday x hour (long form; pivot in Excel)
SELECT weekday_no, send_hour, COUNT(opens) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate
FROM campaigns GROUP BY weekday_no, send_hour ORDER BY weekday_no, send_hour;

-- @newsletter_by_hour: like-for-like hour test (same type, audience and weekday)
SELECT send_hour, COUNT(opens) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate
FROM campaigns WHERE campaign_type='Newsletter'
GROUP BY send_hour ORDER BY open_rate DESC;

-- @weekday_ex_newsletter: weekday test without newsletters (always Tuesday)
-- and without lapsed subscribers (very low openers)
SELECT weekday_no, COUNT(opens) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate
FROM campaigns
WHERE campaign_type<>'Newsletter' AND segment<>'Lapsed 90+ Days'
GROUP BY weekday_no ORDER BY weekday_no;

-- =====================================================================
-- 6. SEND FREQUENCY
-- =====================================================================

-- @frequency_all: all sends, by number of campaigns that week
SELECT sends_in_week, COUNT(DISTINCT week_start) AS weeks, COUNT(*) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  SUM(revenue)/SUM(CASE WHEN revenue IS NOT NULL THEN delivered END)        AS revenue_per_email,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate
FROM campaigns_weekly GROUP BY sends_in_week ORDER BY sends_in_week;

-- @frequency_newsletter: newsletters only. Same email type, audience and day in
-- every week, so a change here comes from the week's volume, not the mix.
SELECT MIN(sends_in_week,5) AS sends_in_week_5plus, COUNT(*) AS newsletters,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(clicks)/SUM(delivered)                                            AS ctr,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate
FROM campaigns_weekly WHERE campaign_type='Newsletter'
GROUP BY MIN(sends_in_week,5) ORDER BY 1;

-- @frequency_4plus: the headline comparison
SELECT CASE WHEN sends_in_week>=4 THEN '4+ sends' ELSE '1-3 sends' END AS week_type,
  COUNT(DISTINCT week_start) AS weeks, COUNT(*) AS sends,
  1.0*SUM(opens)/SUM(CASE WHEN opens IS NOT NULL THEN delivered END)        AS open_rate,
  1.0*SUM(unsubscribes)/SUM(delivered)                                      AS unsub_rate,
  1.0*SUM(CASE WHEN campaign_type='Newsletter' THEN unsubscribes END)
     /SUM(CASE WHEN campaign_type='Newsletter' THEN delivered END)          AS newsletter_unsub_rate
FROM campaigns_weekly GROUP BY 1;

-- @cap_tradeoff: sends above a weekly cap of 2, 3 or 4, keeping the newsletter and
-- the highest-revenue sends. Missing revenue is estimated as conversions x the
-- average order value of that subject line style.
WITH aov AS (
  SELECT subject_line_style, SUM(revenue)/SUM(conversions) AS aov
  FROM campaigns WHERE revenue IS NOT NULL GROUP BY subject_line_style
),
est AS (
  SELECT w.*, COALESCE(w.revenue, w.conversions*a.aov) AS revenue_est
  FROM campaigns_weekly w JOIN aov a USING (subject_line_style)
),
ranked AS (
  SELECT est.*, ROW_NUMBER() OVER (
           PARTITION BY week_start
           ORDER BY (campaign_type='Newsletter') DESC, revenue_est DESC) AS keep_rank
  FROM est
),
caps(cap) AS (VALUES (2),(3),(4)),
nl AS (   -- newsletter unsubscribe rate by weekly volume, 1-2 sends pooled, 5+ pooled
  SELECT MAX(2, MIN(sends_in_week,5)) AS lvl, 1.0*SUM(unsubscribes)/SUM(delivered) AS rate
  FROM campaigns_weekly WHERE campaign_type='Newsletter' GROUP BY 1
)
SELECT cap,
  COUNT(DISTINCT week_start)                                       AS weeks_over_cap,
  SUM(keep_rank>cap)                                               AS sends_over_cap,
  SUM(CASE WHEN keep_rank>cap THEN revenue_est ELSE 0 END)         AS revenue_of_those_sends,
  -- moved to a quiet week: every email in the week gets the lower unsubscribe rate
  SUM(delivered*(n1.rate-CASE WHEN keep_rank>cap THEN n0.rate ELSE n2.rate END)) AS unsubs_avoided_if_moved,
  -- dropped: the send's own unsubscribes go away as well
  SUM(CASE WHEN keep_rank>cap THEN unsubscribes ELSE delivered*(n1.rate-n2.rate) END) AS unsubs_avoided_if_dropped
FROM ranked
JOIN caps  ON sends_in_week>cap
JOIN nl n1 ON n1.lvl=MIN(sends_in_week,5)
JOIN nl n2 ON n2.lvl=cap
JOIN nl n0 ON n0.lvl=2
GROUP BY cap ORDER BY cap;
