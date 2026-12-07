ANALYZE core.dim_customer;
ANALYZE core.dim_article;
ANALYZE staging.stg_transactions;

SET work_mem = '128MB';

TRUNCATE TABLE core.fact_transactions;

INSERT INTO core.fact_transactions (
    transaction_date,
    customer_sk,
    article_sk,
    channel_sk,
    price
)
SELECT
    t.t_dat::DATE,
    c.customer_sk,
    a.article_sk,
    t.sales_channel_id::SMALLINT,
    t.price::NUMERIC(10, 6)
FROM staging.stg_transactions t
INNER JOIN core.dim_customer c ON t.customer_id = c.customer_id
INNER JOIN core.dim_article  a ON t.article_id  = a.article_id;