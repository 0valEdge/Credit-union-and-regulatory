{# Incremental runs rebuild only GL accounts with new or changed balances (delete+insert on gl_account_id). #}
{{ config(alias='MART_EXECUTIVE_FINANCE', unique_key='gl_account_id') }}

select
    g.reporting_date,
    g.gl_account_id,
    g.gl_account_number,
    dg.account_description,
    g.account_category,
    g.ending_balance,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    g._src_loaded_at
from {{ ref('fact_gl_balance') }} g
left join {{ ref('dim_gl_account') }} dg on dg.gl_account_id = g.gl_account_id
{% if is_incremental() %}
where g.gl_account_id in (
    select gl_account_id from {{ ref('fact_gl_balance') }} where _src_loaded_at > {{ edw_watermark() }}
)
{% endif %}
