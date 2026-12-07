DROP TABLE IF EXISTS core.fact_transactions CASCADE;

CREATE TABLE core.fact_transactions (
    transaction_date DATE NOT NULL,
    customer_sk INT NOT NULL,
    article_sk INT NOT NULL,
    channel_sk SMALLINT NOT NULL,
    price NUMERIC(10, 6) NOT NULL
) PARTITION BY RANGE (transaction_date);

DO $$
DECLARE
    ay_baslangic DATE := '2018-09-01';
    ay_bitis     DATE;
    parca_adi    TEXT;
BEGIN
    WHILE ay_baslangic <= '2020-09-01' LOOP
        ay_bitis  := (ay_baslangic + INTERVAL '1 month')::DATE;
        parca_adi := 'fact_transactions_' || TO_CHAR(ay_baslangic, 'YYYY_MM');

        EXECUTE format(
            'CREATE TABLE core.%I PARTITION OF core.fact_transactions
             FOR VALUES FROM (%L) TO (%L);',
            parca_adi, ay_baslangic, ay_bitis
        );

        ay_baslangic := ay_bitis;
    END LOOP;
END $$;

CREATE TABLE core.fact_transactions_default
    PARTITION OF core.fact_transactions DEFAULT;