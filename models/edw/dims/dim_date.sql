{{ config(alias='DIM_DATE', unique_key='date_key') }}

with dates as (

    select dateadd(day, seq4(), '2015-01-01'::date) as d
    from table(generator(rowcount => 7670))

)

select
    to_number(to_char(d, 'YYYYMMDD')) as date_key,
    d as full_date,
    year(d) as calendar_year,
    quarter(d) as calendar_quarter,
    month(d) as calendar_month,
    monthname(d) as month_name,
    day(d) as day_of_month,
    dayofweekiso(d) as day_of_week,
    date_trunc('month', d) as month_start_date,
    last_day(d, 'month') as month_end_date,
    date_trunc('quarter', d) as quarter_start_date,
    last_day(d, 'quarter') as quarter_end_date,
    date_trunc('year', d) as year_start_date,
    dayofweekiso(d) in (6, 7) as is_weekend,
    d = last_day(d, 'quarter') as is_quarter_end
from dates
{% if is_incremental() %}
where d > (select coalesce(max(full_date), '1900-01-01'::date) from {{ this }})
{% endif %}
