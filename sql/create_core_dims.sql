DROP TABLE IF EXISTS core.dim_article CASCADE;
CREATE TABLE core.dim_article (
    article_sk INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    article_id VARCHAR(15) NOT NULL UNIQUE,
    product_code VARCHAR(15) NOT NULL,
    prod_name VARCHAR(150) NOT NULL,
    product_type_name VARCHAR(100) NOT NULL,
    product_group_name VARCHAR(100) NOT NULL,
    graphical_appearance_name VARCHAR(100) NOT NULL,
    colour_group_name VARCHAR(50) NOT NULL,
    department_name VARCHAR(100) NOT NULL,
    index_group_name VARCHAR(50) NOT NULL,
    section_name VARCHAR(100) NOT NULL,
    garment_group_name VARCHAR(100) NOT NULL,
    detail_desc TEXT
);

DROP TABLE IF EXISTS core.dim_customer CASCADE;
CREATE TABLE core.dim_customer (
    customer_sk INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id VARCHAR(64) NOT NULL UNIQUE,
    club_member_status VARCHAR(20) NOT NULL,
    fashion_news_frequency VARCHAR(20) NOT NULL,
    is_active BOOLEAN NOT NULL,
    age SMALLINT,
    age_group VARCHAR(15) NOT NULL,
    postal_code VARCHAR(64)
);

DROP TABLE IF EXISTS core.dim_date CASCADE;
CREATE TABLE core.dim_date (
    full_date DATE PRIMARY KEY,
    year SMALLINT NOT NULL,
    quarter SMALLINT NOT NULL,
    month SMALLINT NOT NULL,
    month_name VARCHAR(15) NOT NULL,
    day SMALLINT NOT NULL,
    day_of_week SMALLINT NOT NULL,
    day_name VARCHAR(15) NOT NULL,
    is_weekend BOOLEAN NOT NULL,
    year_month CHAR(7) NOT NULL
);

DROP TABLE IF EXISTS core.dim_channel CASCADE;
CREATE TABLE core.dim_channel (
    channel_sk SMALLINT PRIMARY KEY,
    channel_name VARCHAR(30) NOT NULL UNIQUE
);