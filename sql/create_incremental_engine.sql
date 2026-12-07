CREATE TABLE IF NOT EXISTS core.etl_audit_log (
    log_id BIGSERIAL PRIMARY KEY,
    job_name VARCHAR(100) NOT NULL,
    target_table VARCHAR(100) NOT NULL,
    min_data_date DATE,
    max_data_date DATE,
    rows_deleted BIGINT DEFAULT 0,
    rows_inserted BIGINT DEFAULT 0,
    status VARCHAR(20) NOT NULL,
    executed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE PROCEDURE core.sp_load_fact_incremental()
LANGUAGE plpgsql
AS $$
DECLARE
    v_ay_baslangic   DATE;
    v_ay_bitis       DATE;
    v_parca_adi      TEXT;
    v_gun            DATE;
    v_min_tarih      DATE;
    v_max_tarih      DATE;
    v_silinen        BIGINT := 0;
    v_toplam_silinen BIGINT := 0;
    v_eklenen        BIGINT := 0;
BEGIN
    
    IF NOT EXISTS (SELECT 1 FROM staging.stg_transactions) THEN
        RAISE NOTICE 'staging.stg_transactions bos; islem atlandi.';
        RETURN;
    END IF;

    
    PERFORM set_config('work_mem', '128MB', true);

    SELECT MIN(t_dat::DATE), MAX(t_dat::DATE)
    INTO v_min_tarih, v_max_tarih
    FROM staging.stg_transactions;

    
    INSERT INTO core.dim_date (
        full_date, year, quarter, month, month_name,
        day, day_of_week, day_name, is_weekend, year_month
    )
    SELECT DISTINCT
        t_dat::DATE,
        EXTRACT(YEAR FROM t_dat::DATE)::SMALLINT,
        EXTRACT(QUARTER FROM t_dat::DATE)::SMALLINT,
        EXTRACT(MONTH FROM t_dat::DATE)::SMALLINT,
        TO_CHAR(t_dat::DATE, 'FMMonth'),
        EXTRACT(DAY FROM t_dat::DATE)::SMALLINT,
        EXTRACT(ISODOW FROM t_dat::DATE)::SMALLINT,
        TO_CHAR(t_dat::DATE, 'FMDay'),
        (EXTRACT(ISODOW FROM t_dat::DATE) IN (6, 7)),
        TO_CHAR(t_dat::DATE, 'YYYY-MM')
    FROM staging.stg_transactions
    ON CONFLICT (full_date) DO NOTHING;

    
    FOR v_ay_baslangic IN
        SELECT DISTINCT DATE_TRUNC('month', t_dat::DATE)::DATE
        FROM staging.stg_transactions
        ORDER BY 1
    LOOP
        v_ay_bitis  := (v_ay_baslangic + INTERVAL '1 month')::DATE;
        v_parca_adi := 'fact_transactions_' || TO_CHAR(v_ay_baslangic, 'YYYY_MM');

        IF to_regclass('core.' || v_parca_adi) IS NULL THEN
            EXECUTE format(
                'CREATE TABLE core.%I PARTITION OF core.fact_transactions
                 FOR VALUES FROM (%L) TO (%L);',
                v_parca_adi, v_ay_baslangic, v_ay_bitis
            );
            RAISE NOTICE 'Yeni partition olusturuldu: core.%', v_parca_adi;
        END IF;
    END LOOP;

    
    FOR v_gun IN
        SELECT DISTINCT t_dat::DATE
        FROM staging.stg_transactions
        ORDER BY 1
    LOOP
        EXECUTE format(
            'DELETE FROM core.fact_transactions WHERE transaction_date = %L;',
            v_gun
        );
        GET DIAGNOSTICS v_silinen = ROW_COUNT;
        v_toplam_silinen := v_toplam_silinen + v_silinen;
    END LOOP;

    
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
    INNER JOIN core.dim_customer c ON TRIM(t.customer_id) = c.customer_id
    INNER JOIN core.dim_article  a ON TRIM(t.article_id)  = a.article_id;

    GET DIAGNOSTICS v_eklenen = ROW_COUNT;

    
    INSERT INTO core.etl_audit_log (
        job_name, target_table, min_data_date, max_data_date,
        rows_deleted, rows_inserted, status
    )
    VALUES (
        'sp_load_fact_incremental', 'core.fact_transactions',
        v_min_tarih, v_max_tarih,
        v_toplam_silinen, v_eklenen, 'SUCCESS'
    );

    RAISE NOTICE 'Artımlı yükleme tamamlandı (% - %): % satır silindi, % satır eklendi.',
        v_min_tarih, v_max_tarih, v_toplam_silinen, v_eklenen;
END;
$$;