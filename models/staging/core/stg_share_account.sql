{{ config(alias='STG_SHARE_ACCOUNT', unique_key='account_id') }}

with source as (

    select *
    from {{ source('core', 'share_account') }}
    where account_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by account_id order by _loaded_at desc) = 1

)

select
    account_id as account_id,
    member_id as member_id,
    nullif(trim(account_number),'') as account_number,
    upper(nullif(trim(product_type),'')) as product_type,
    upper(nullif(trim(account_status),'')) as account_status,
    opened_date as opened_date,
    closed_date as closed_date,
    ledger_balance as ledger_balance,
    available_balance as available_balance,
    interest_rate as interest_rate,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'account_id',
        'member_id',
        'account_number',
        'product_type',
        'account_status',
        'opened_date',
        'closed_date',
        'ledger_balance',
        'available_balance',
        'interest_rate'
    ]) }} as _row_hash,
    case
        when ledger_balance < 0 then 'NEGATIVE_LEDGER_BALANCE'
        else 'VALID'
    end as _dq_status
from source
