select
    PARSE_DATE('%Y%m', REPLACE(YEAR_MONTH, '-', '')) as month,
    REGIONAL_OFFICE_NAME                          as region_name,
    ICB_CODE                                      as icb_code,
    ICB_NAME                                      as icb_name,
    SPLIT(BNF_CHAPTER_PLUS_CODE, ': ')[OFFSET(0)] as chapter_code,
    SPLIT(BNF_CHAPTER_PLUS_CODE, ': ')[OFFSET(1)] as chapter_name,
    items,
    nic,
    actual_cost,
    ICB_NAME != 'UNIDENTIFIED'                    as is_identified
from {{ source('nhs_raw', 'epd_monthly') }}