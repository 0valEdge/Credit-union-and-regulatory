{{ config(alias='STG_INCOME_STATEMENT_LINE', unique_key='income_line_id') }}

with source as (

    select *
    from {{ source('finance', 'income_statement_line') }}
    where income_line_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by income_line_id order by _loaded_at desc) = 1

)

select
    income_line_id as income_line_id,
    gl_account_id as gl_account_id,
    reporting_date as reporting_date,
    interest_income as interest_income,
    interest_expense as interest_expense,
    fee_income as fee_income,
    operating_expense as operating_expense,
    provision_expense as provision_expense,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'income_line_id',
        'gl_account_id',
        'reporting_date',
        'interest_income',
        'interest_expense',
        'fee_income',
        'operating_expense',
        'provision_expense'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
