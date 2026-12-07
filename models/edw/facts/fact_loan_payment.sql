{{ config(alias='FACT_LOAN_PAYMENT', unique_key='payment_id') }}

select
    p.payment_id,
    p.loan_id,
    to_number(to_char(p.payment_date, 'YYYYMMDD')) as payment_date_key,
    p.payment_date,
    p.principal_paid,
    p.interest_paid,
    p.total_paid,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    p._src_loaded_at
from {{ ref('stg_loan_payment') }} p
where p._dq_status = 'VALID'
{% if is_incremental() %}
  and p._src_loaded_at > {{ edw_watermark() }}
{% endif %}
