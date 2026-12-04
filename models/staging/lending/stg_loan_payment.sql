{{ config(alias='STG_LOAN_PAYMENT', unique_key='payment_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_payment') }}
    where payment_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by payment_id order by _loaded_at desc) = 1

)

select
    payment_id as payment_id,
    loan_id as loan_id,
    payment_date as payment_date,
    principal_paid as principal_paid,
    interest_paid as interest_paid,
    total_paid as total_paid,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'payment_id',
        'loan_id',
        'payment_date',
        'principal_paid',
        'interest_paid',
        'total_paid'
    ]) }} as _row_hash,
    case
        when total_paid <> principal_paid + interest_paid then 'PAYMENT_NOT_BALANCED'
        else 'VALID'
    end as _dq_status
from source
