with products as (
    -- 12-month totals per product
    select
        presentation_code,
        presentation_name,
        chemical,
        chapter_name,
        is_generic,
        generic_code,
        sum(items)          as items,
        sum(total_quantity) as quantity,
        sum(actual_cost)    as cost
    from {{ ref('stg_epd_products') }}
    group by 1, 2, 3, 4, 5, 6
),

generics as (
    -- real generic products only (drops "Generic X" placeholders for brand-only medicines)
    select
        presentation_code,
        presentation_name                as generic_name,
        SAFE_DIVIDE(cost, quantity)      as generic_unit_cost
    from products
    where is_generic
      and not starts_with(presentation_name, 'Generic ')
),

brands as (
    -- branded products that have a matching generic code
    select *
    from products
    where not is_generic
      and generic_code is not null
)

select
    b.chapter_name,
    b.chemical,
    b.presentation_code,
    b.presentation_name                                   as brand_name,
    g.generic_name,
    b.items,
    b.quantity,
    b.cost                                                as brand_cost,
    SAFE_DIVIDE(b.cost, b.quantity)                       as brand_unit_cost,
    g.generic_unit_cost,
    GREATEST(
        (SAFE_DIVIDE(b.cost, b.quantity) - g.generic_unit_cost) * b.quantity,
        0
    )                                                     as potential_saving,
    starts_with(b.presentation_code, '0408')              as needs_clinical_review
from brands b
join generics g
  on b.generic_code = g.presentation_code