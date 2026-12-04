{{ config(alias='STG_ACCOUNT_HOLD', unique_key='hold_id') }}

with source as (

    select *
    from {{ source('core', 'account_hold') }}
    where hold_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by hold_id order by _loaded_at desc) = 1

)

select
    hold_id as hold_id,
    account_id as account_id,
    hold_amount as hold_amount,
    nullif(trim(hold_reason),'') as hold_reason,
    hold_start_date as hold_start_date,
    hold_expiration_date as hold_expiration_date,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'hold_id',
        'account_id',
        'hold_amount',
        'hold_reason',
        'hold_start_date',
        'hold_expiration_date'
    ]) }} as _row_hash,
    case
        when hold_expiration_date < hold_start_date then 'INVALID_HOLD_DATES'
        else 'VALID'
    end as _dq_status
from source
