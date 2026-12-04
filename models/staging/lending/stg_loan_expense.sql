{{ config(alias='STG_LOAN_EXPENSE', unique_key='expense_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_expense') }}
    where expense_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by expense_id order by _loaded_at desc) = 1

)

select
    expense_id as expense_id,
    loan_id as loan_id,
    expense_date as expense_date,
    funding_cost as funding_cost,
    servicing_cost as servicing_cost,
    credit_loss as credit_loss,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'expense_id',
        'loan_id',
        'expense_date',
        'funding_cost',
        'servicing_cost',
        'credit_loss'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
