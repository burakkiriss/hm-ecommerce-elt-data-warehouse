DROP TABLE IF EXISTS staging.stg_articles;
CREATE UNLOGGED TABLE staging.stg_articles (
    article_id TEXT,
    product_code TEXT,
    prod_name TEXT,
    product_type_no TEXT,
    product_type_name TEXT,
    product_group_name TEXT,
    graphical_appearance_no TEXT,
    graphical_appearance_name TEXT,
    colour_group_code TEXT,
    colour_group_name TEXT,
    perceived_colour_value_id TEXT,
    perceived_colour_value_name TEXT,
    perceived_colour_master_id TEXT,
    perceived_colour_master_name TEXT,
    department_no TEXT,
    department_name TEXT,
    index_code TEXT,
    index_name TEXT,
    index_group_no TEXT,
    index_group_name TEXT,
    section_no TEXT,
    section_name TEXT,
    garment_group_no TEXT,
    garment_group_name TEXT,
    detail_desc TEXT
);

DROP TABLE IF EXISTS staging.stg_customers;
CREATE UNLOGGED TABLE staging.stg_customers (
    customer_id TEXT,
    fn TEXT,
    active TEXT,
    club_member_status TEXT,
    fashion_news_frequency TEXT,
    age TEXT,
    postal_code TEXT
);

DROP TABLE IF EXISTS staging.stg_transactions;
CREATE UNLOGGED TABLE staging.stg_transactions (
    t_dat TEXT,
    customer_id TEXT,
    article_id TEXT,
    price TEXT,
    sales_channel_id TEXT
);