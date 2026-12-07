{#
  Rebuilds all balances of any GL account whose balances or master record changed
  since the last run (delete+insert on gl_account_id).
#}
{{ config(alias='FACT_GL_BALANCE', incremental_strategy='delete+insert', unique_key='gl_account_id') }}

select
    b.reporting_date,
    b.gl_account_id,
    g.gl_account_number,
    g.account_category,
    b.ending_balance,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    greatest(b._src_loaded_at, coalesce(g._src_loaded_at, b._src_loaded_at)) as _src_loaded_at
from {{ ref('stg_gl_balance') }} b
left join {{ ref('stg_gl_account_master') }} g on g.gl_account_id = b.gl_account_id
{% if is_incremental() %}
where b.gl_account_id in (
    select gl_account_id from {{ ref('stg_gl_balance') }} where _src_loaded_at > {{ edw_watermark() }}
    union
    select gl_account_id from {{ ref('stg_gl_account_master') }} where _src_loaded_at > {{ edw_watermark() }}
)
{% endif %}
