select
    month,
    region_name,
    icb_code,
    icb_name,
    chapter_code,
    chapter_name,
    is_identified,
    items,
    actual_cost,
    SAFE_DIVIDE(actual_cost, items) as cost_per_item
from {{ ref('stg_epd_monthly') }}