SET work_mem = '128MB';

DROP MATERIALIZED VIEW IF EXISTS mart.mv_monthly_category_sales;

CREATE MATERIALIZED VIEW mart.mv_monthly_category_sales AS
SELECT
    d.year_month,
    d.year,
    d.quarter,
    d.month,
    ch.channel_name,
    a.index_group_name,
    a.product_group_name,
    COUNT(*) AS total_transactions,
    COUNT(DISTINCT f.customer_sk) AS unique_customers,
    ROUND(SUM(f.price), 2) AS total_revenue,
    ROUND(AVG(f.price), 4) AS avg_item_price
FROM core.fact_transactions f
INNER JOIN core.dim_date d     ON f.transaction_date = d.full_date
INNER JOIN core.dim_channel ch ON f.channel_sk = ch.channel_sk
INNER JOIN core.dim_article a  ON f.article_sk = a.article_sk
GROUP BY
    d.year_month, d.year, d.quarter, d.month,
    ch.channel_name, a.index_group_name, a.product_group_name;

CREATE UNIQUE INDEX idx_mv_monthly_cat_pk
    ON mart.mv_monthly_category_sales (year_month, channel_name, index_group_name, product_group_name);


DROP MATERIALIZED VIEW IF EXISTS mart.mv_customer_segment_sales;

CREATE MATERIALIZED VIEW mart.mv_customer_segment_sales AS
SELECT
    d.year_month,
    ch.channel_name,
    cu.age_group,
    cu.club_member_status,
    cu.fashion_news_frequency,
    COUNT(*) AS total_transactions,
    COUNT(DISTINCT f.customer_sk) AS unique_customers,
    ROUND(SUM(f.price), 2) AS total_revenue
FROM core.fact_transactions f
INNER JOIN core.dim_date d      ON f.transaction_date = d.full_date
INNER JOIN core.dim_channel ch  ON f.channel_sk = ch.channel_sk
INNER JOIN core.dim_customer cu ON f.customer_sk = cu.customer_sk
GROUP BY
    d.year_month, ch.channel_name,
    cu.age_group, cu.club_member_status, cu.fashion_news_frequency;

CREATE UNIQUE INDEX idx_mv_cust_seg_pk
    ON mart.mv_customer_segment_sales (year_month, channel_name, age_group, club_member_status, fashion_news_frequency);


ANALYZE mart.mv_monthly_category_sales;
ANALYZE mart.mv_customer_segment_sales;