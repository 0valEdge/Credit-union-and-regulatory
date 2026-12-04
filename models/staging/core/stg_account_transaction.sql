{{ config(alias='STG_ACCOUNT_TRANSACTION', unique_key='transaction_id') }}

with source as (

    select *
    from {{ source('core', 'account_transaction') }}
    where transaction_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by transaction_id order by _loaded_at desc) = 1

)

select
    transaction_id as transaction_id,
    account_id as account_id,
    transaction_date as transaction_date,
    posting_date as posting_date,
    upper(nullif(trim(transaction_type),'')) as transaction_type,
    amount as amount,
    running_balance as running_balance,
    upper(nullif(trim(source_system),'')) as source_system,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'transaction_id',
        'account_id',
        'transaction_date',
        'posting_date',
        'transaction_type',
        'amount',
        'running_balance',
        'source_system'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
