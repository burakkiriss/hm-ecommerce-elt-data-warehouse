WITH cleaned AS (
    SELECT
        TRIM(customer_id) AS customer_id,
        COALESCE(UPPER(NULLIF(TRIM(club_member_status), '')), 'UNKNOWN') AS club_member_status,
        COALESCE(UPPER(NULLIF(TRIM(fashion_news_frequency), '')), 'UNKNOWN') AS fashion_news_frequency,
        CASE
            WHEN TRIM(active) IN ('1', '1.0') THEN TRUE
            ELSE FALSE
        END AS is_active,
        NULLIF(TRIM(age), '')::NUMERIC::SMALLINT AS age_num,
        NULLIF(TRIM(postal_code), '') AS postal_code
    FROM staging.stg_customers
)
INSERT INTO core.dim_customer (
    customer_id,
    club_member_status,
    fashion_news_frequency,
    is_active,
    age,
    age_group,
    postal_code
)
SELECT
    customer_id,
    club_member_status,
    fashion_news_frequency,
    is_active,
    age_num,
    CASE
        WHEN age_num IS NULL THEN 'Unknown'
        WHEN age_num < 20    THEN 'Under 20'
        WHEN age_num < 30    THEN '20-29'
        WHEN age_num < 40    THEN '30-39'
        WHEN age_num < 50    THEN '40-49'
        WHEN age_num < 60    THEN '50-59'
        ELSE '60+'
    END AS age_group,
    postal_code
FROM cleaned
ON CONFLICT (customer_id) DO UPDATE SET
    club_member_status     = EXCLUDED.club_member_status,
    fashion_news_frequency = EXCLUDED.fashion_news_frequency,
    is_active              = EXCLUDED.is_active,
    age                    = EXCLUDED.age,
    age_group              = EXCLUDED.age_group,
    postal_code            = EXCLUDED.postal_code
WHERE
    core.dim_customer.club_member_status        IS DISTINCT FROM EXCLUDED.club_member_status
    OR core.dim_customer.fashion_news_frequency IS DISTINCT FROM EXCLUDED.fashion_news_frequency
    OR core.dim_customer.is_active              IS DISTINCT FROM EXCLUDED.is_active
    OR core.dim_customer.age                    IS DISTINCT FROM EXCLUDED.age
    OR core.dim_customer.age_group              IS DISTINCT FROM EXCLUDED.age_group
    OR core.dim_customer.postal_code            IS DISTINCT FROM EXCLUDED.postal_code;