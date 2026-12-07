{{ config(alias='FACT_ACCOUNT_TRANSACTION', unique_key='transaction_id') }}

select
    t.transaction_id,
    t.account_id,
    a.member_id,
    t.transaction_date as transaction_ts,
    t.posting_date,
    to_number(to_char(t.posting_date, 'YYYYMMDD')) as posting_date_key,
    t.transaction_type,
    t.amount,
    t.source_system,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    t._src_loaded_at
from {{ ref('stg_account_transaction') }} t
left join {{ ref('stg_share_account') }} a on a.account_id = t.account_id
{% if is_incremental() %}
where t._src_loaded_at > {{ edw_watermark() }}
{% endif %}
