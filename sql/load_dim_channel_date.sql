INSERT INTO core.dim_channel (channel_sk, channel_name)
VALUES 
    (1, 'Physical Store'),
    (2, 'Online')
ON CONFLICT (channel_sk) DO NOTHING;

INSERT INTO core.dim_date (
    full_date,
    year,
    quarter,
    month,
    month_name,
    day,
    day_of_week,
    day_name,
    is_weekend,
    year_month
)
SELECT
    d::DATE AS full_date,
    EXTRACT(YEAR FROM d)::SMALLINT AS year,
    EXTRACT(QUARTER FROM d)::SMALLINT AS quarter,
    EXTRACT(MONTH FROM d)::SMALLINT AS month,
    TO_CHAR(d, 'FMMonth') AS month_name,
    EXTRACT(DAY FROM d)::SMALLINT AS day,
    EXTRACT(ISODOW FROM d)::SMALLINT AS day_of_week,
    TO_CHAR(d, 'FMDay') AS day_name,
    (EXTRACT(ISODOW FROM d) IN (6, 7)) AS is_weekend,
    TO_CHAR(d, 'YYYY-MM') AS year_month
FROM generate_series('2018-01-01'::DATE, '2020-12-31'::DATE, INTERVAL '1 day') AS d
ON CONFLICT (full_date) DO NOTHING;