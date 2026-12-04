{{ config(alias='STG_LOAN_ACCOUNT', unique_key='loan_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_account') }}
    where loan_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by loan_id order by _loaded_at desc) = 1

)

select
    loan_id as loan_id,
    member_id as member_id,
    application_id as application_id,
    nullif(trim(loan_number),'') as loan_number,
    upper(nullif(trim(loan_type),'')) as loan_type,
    upper(nullif(trim(loan_status),'')) as loan_status,
    original_amount as original_amount,
    principal_balance as principal_balance,
    accrued_interest as accrued_interest,
    interest_rate as interest_rate,
    origination_date as origination_date,
    maturity_date as maturity_date,
    days_past_due as days_past_due,
    nonaccrual_flag as nonaccrual_flag,
    restructured_flag as restructured_flag,
    charged_off_flag as charged_off_flag,
    created_at as created_at,
    updated_at as updated_at,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'loan_id',
        'member_id',
        'application_id',
        'loan_number',
        'loan_type',
        'loan_status',
        'original_amount',
        'principal_balance',
        'accrued_interest',
        'interest_rate',
        'origination_date',
        'maturity_date',
        'days_past_due',
        'nonaccrual_flag',
        'restructured_flag',
        'charged_off_flag',
        'created_at',
        'updated_at'
    ]) }} as _row_hash,
    case
        when days_past_due < 0 then 'NEGATIVE_DPD'
        when principal_balance < 0 then 'NEGATIVE_PRINCIPAL'
        when upper(trim(loan_status)) = 'CLOSED' and principal_balance <> 0 then 'CLOSED_WITH_BALANCE'
        else 'VALID'
    end as _dq_status
from source
