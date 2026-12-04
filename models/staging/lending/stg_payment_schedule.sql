{{ config(alias='STG_PAYMENT_SCHEDULE', unique_key='schedule_id') }}

with source as (

    select *
    from {{ source('lending', 'payment_schedule') }}
    where schedule_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by schedule_id order by _loaded_at desc) = 1

)

select
    schedule_id as schedule_id,
    loan_id as loan_id,
    due_date as due_date,
    scheduled_amount as scheduled_amount,
    paid_amount as paid_amount,
    unpaid_amount as unpaid_amount,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'schedule_id',
        'loan_id',
        'due_date',
        'scheduled_amount',
        'paid_amount',
        'unpaid_amount'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
