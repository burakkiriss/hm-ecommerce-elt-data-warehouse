DROP TABLE IF EXISTS core.fact_transactions_2020_10;

REFRESH MATERIALIZED VIEW CONCURRENTLY mart.mv_monthly_category_sales;
REFRESH MATERIALIZED VIEW CONCURRENTLY mart.mv_customer_segment_sales;

CREATE OR REPLACE VIEW mart.v_monthly_category_sales AS
SELECT * FROM mart.mv_monthly_category_sales;

CREATE OR REPLACE VIEW mart.v_customer_segment_sales AS
SELECT * FROM mart.mv_customer_segment_sales;