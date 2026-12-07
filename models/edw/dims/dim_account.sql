{{ config(alias='DIM_ACCOUNT', unique_key='account_id') }}

select
    md5(to_varchar(account_id)) as account_key,
    account_id,
    member_id,
    account_number,
    product_type,
    account_status,
    opened_date,
    closed_date,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    _src_loaded_at
from {{ ref('stg_share_account') }}
where _dq_status = 'VALID'
{% if is_incremental() %}
  and _src_loaded_at > {{ edw_watermark() }}
{% endif %}
