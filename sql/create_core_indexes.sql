SET maintenance_work_mem = '512MB';

CREATE INDEX IF NOT EXISTS idx_fact_customer_sk
    ON core.fact_transactions (customer_sk);

CREATE INDEX IF NOT EXISTS idx_fact_article_sk
    ON core.fact_transactions (article_sk);

CREATE INDEX IF NOT EXISTS idx_fact_date_channel_inc_price
    ON core.fact_transactions (transaction_date, channel_sk)
    INCLUDE (price);