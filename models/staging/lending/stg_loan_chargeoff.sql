{{ config(alias='STG_LOAN_CHARGEOFF', unique_key='chargeoff_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_chargeoff') }}
    where chargeoff_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by chargeoff_id order by _loaded_at desc) = 1

)

select
    chargeoff_id as chargeoff_id,
    loan_id as loan_id,
    chargeoff_date as chargeoff_date,
    chargeoff_amount as chargeoff_amount,
    upper(nullif(trim(gross_net_flag),'')) as gross_net_flag,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'chargeoff_id',
        'loan_id',
        'chargeoff_date',
        'chargeoff_amount',
        'gross_net_flag'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
