{#
  Aggregated per reporting date + item code. Any reporting date affected by a changed GL balance,
  or by a changed mapping, is fully recalculated (delete+insert on reporting_date).
#}
{{ config(alias='FACT_REGULATORY_BALANCE', incremental_strategy='delete+insert', unique_key='reporting_date') }}

with balances as (

    select * from {{ ref('stg_gl_balance') }}

),

mappings as (

    select * from {{ ref('stg_regulatory_account_mapping') }}

){% if is_incremental() %},

changed_dates as (

    select reporting_date from balances where _src_loaded_at > {{ edw_watermark() }}
    union
    select b.reporting_date
    from balances b
    join mappings m
      on m.gl_account_id = b.gl_account_id
     and b.reporting_date >= m.effective_date
     and b.reporting_date < coalesce(m.expiration_date, '9999-12-31'::date)
    where m._src_loaded_at > {{ edw_watermark() }}

){% endif %}

select
    b.reporting_date,
    m.regulatory_item_code,
    sum(b.ending_balance * m.sign_factor) as reported_amount,
    count(*) as mapped_gl_account_count,
    max(m.approved_by) as approved_by,
    max(m.approval_date) as approval_date,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    max(greatest(b._src_loaded_at, m._src_loaded_at)) as _src_loaded_at
from balances b
join mappings m
  on m.gl_account_id = b.gl_account_id
 and b.reporting_date >= m.effective_date
 and b.reporting_date < coalesce(m.expiration_date, '9999-12-31'::date)
{% if is_incremental() %}
where b.reporting_date in (select reporting_date from changed_dates)
{% endif %}
group by b.reporting_date, m.regulatory_item_code
