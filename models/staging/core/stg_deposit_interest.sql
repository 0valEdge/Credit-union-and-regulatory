{{ config(alias='STG_DEPOSIT_INTEREST', unique_key='interest_id') }}

with source as (

    select *
    from {{ source('core', 'deposit_interest') }}
    where interest_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by interest_id order by _loaded_at desc) = 1

)

select
    interest_id as interest_id,
    account_id as account_id,
    posting_date as posting_date,
    interest_paid as interest_paid,
    interest_rate as interest_rate,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'interest_id',
        'account_id',
        'posting_date',
        'interest_paid',
        'interest_rate'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
