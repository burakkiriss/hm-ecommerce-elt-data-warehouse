EXPLAIN (ANALYZE, BUFFERS)
SELECT
    d.year_month,
    ch.channel_name,
    a.index_group_name,
    COUNT(*) AS total_transactions,
    ROUND(SUM(f.price), 2) AS total_revenue
FROM core.fact_transactions f
INNER JOIN core.dim_date d     ON f.transaction_date = d.full_date
INNER JOIN core.dim_channel ch ON f.channel_sk = ch.channel_sk
INNER JOIN core.dim_article a  ON f.article_sk = a.article_sk
GROUP BY d.year_month, ch.channel_name, a.index_group_name
ORDER BY d.year_month, ch.channel_name, total_revenue DESC;



EXPLAIN (ANALYZE, BUFFERS)
SELECT
    year_month,
    channel_name,
    index_group_name,
    SUM(total_transactions) AS total_transactions,
    ROUND(SUM(total_revenue), 2) AS total_revenue
FROM mart.mv_monthly_category_sales
GROUP BY year_month, channel_name, index_group_name
ORDER BY year_month, channel_name, total_revenue DESC;