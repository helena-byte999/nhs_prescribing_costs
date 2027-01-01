select
    PARSE_DATE('%Y%m', REPLACE(YEAR_MONTH, '-', '')) as month,
    SPLIT(BNF_CHAPTER_PLUS_CODE, ': ')[OFFSET(0)]    as chapter_code,
    SPLIT(BNF_CHAPTER_PLUS_CODE, ': ')[OFFSET(1)]    as chapter_name,
    BNF_CHEMICAL_SUBSTANCE                           as chemical,
    BNF_PRESENTATION_CODE                            as presentation_code,
    BNF_PRESENTATION_NAME                            as presentation_name,
    items,
    total_quantity,
    actual_cost,
    SUBSTR(BNF_PRESENTATION_CODE, 10, 2) = 'AA'      as is_generic,
    CASE
        WHEN LENGTH(BNF_PRESENTATION_CODE) = 15
        THEN CONCAT(
            SUBSTR(BNF_PRESENTATION_CODE, 1, 9),
            'AA',
            SUBSTR(BNF_PRESENTATION_CODE, 14, 2),
            SUBSTR(BNF_PRESENTATION_CODE, 14, 2)
        )
    END                                              as generic_code
from {{ source('nhs_raw', 'epd_products') }}