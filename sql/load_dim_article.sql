INSERT INTO core.dim_article (
    article_id,
    product_code,
    prod_name,
    product_type_name,
    product_group_name,
    graphical_appearance_name,
    colour_group_name,
    department_name,
    index_group_name,
    section_name,
    garment_group_name,
    detail_desc
)
SELECT
    TRIM(article_id),
    TRIM(product_code),
    COALESCE(NULLIF(TRIM(prod_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(product_type_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(product_group_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(graphical_appearance_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(colour_group_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(department_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(index_group_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(section_name), ''), 'Unknown'),
    COALESCE(NULLIF(TRIM(garment_group_name), ''), 'Unknown'),
    NULLIF(TRIM(detail_desc), '')
FROM staging.stg_articles
ON CONFLICT (article_id) DO UPDATE SET
    prod_name                 = EXCLUDED.prod_name,
    product_type_name         = EXCLUDED.product_type_name,
    product_group_name        = EXCLUDED.product_group_name,
    graphical_appearance_name = EXCLUDED.graphical_appearance_name,
    colour_group_name         = EXCLUDED.colour_group_name,
    department_name           = EXCLUDED.department_name,
    index_group_name          = EXCLUDED.index_group_name,
    section_name              = EXCLUDED.section_name,
    garment_group_name        = EXCLUDED.garment_group_name,
    detail_desc               = EXCLUDED.detail_desc
WHERE
    core.dim_article.prod_name                 IS DISTINCT FROM EXCLUDED.prod_name
    OR core.dim_article.product_type_name      IS DISTINCT FROM EXCLUDED.product_type_name
    OR core.dim_article.product_group_name     IS DISTINCT FROM EXCLUDED.product_group_name
    OR core.dim_article.graphical_appearance_name IS DISTINCT FROM EXCLUDED.graphical_appearance_name
    OR core.dim_article.colour_group_name      IS DISTINCT FROM EXCLUDED.colour_group_name
    OR core.dim_article.department_name        IS DISTINCT FROM EXCLUDED.department_name
    OR core.dim_article.index_group_name       IS DISTINCT FROM EXCLUDED.index_group_name
    OR core.dim_article.section_name           IS DISTINCT FROM EXCLUDED.section_name
    OR core.dim_article.garment_group_name     IS DISTINCT FROM EXCLUDED.garment_group_name
    OR core.dim_article.detail_desc            IS DISTINCT FROM EXCLUDED.detail_desc;