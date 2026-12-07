{{ config(alias='DIM_LOAN', unique_key='loan_id') }}

select
    md5(to_varchar(loan_id)) as loan_key,
    loan_id,
    member_id,
    application_id,
    loan_number,
    loan_type,
    origination_date,
    maturity_date,
    original_amount,
    interest_rate,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    _src_loaded_at
from {{ ref('stg_loan_account') }}
where _dq_status = 'VALID'
{% if is_incremental() %}
  and _src_loaded_at > {{ edw_watermark() }}
{% endif %}
