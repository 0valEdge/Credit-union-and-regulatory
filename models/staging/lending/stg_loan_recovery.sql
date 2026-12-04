{{ config(alias='STG_LOAN_RECOVERY', unique_key='recovery_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_recovery') }}
    where recovery_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by recovery_id order by _loaded_at desc) = 1

)

select
    recovery_id as recovery_id,
    loan_id as loan_id,
    recovery_date as recovery_date,
    recovery_amount as recovery_amount,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'recovery_id',
        'loan_id',
        'recovery_date',
        'recovery_amount'
    ]) }} as _row_hash,
    case
        when recovery_amount < 0 then 'NEGATIVE_RECOVERY'
        else 'VALID'
    end as _dq_status
from source
