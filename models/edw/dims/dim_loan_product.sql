{{ config(alias='DIM_LOAN_PRODUCT', unique_key='loan_product_key') }}

select distinct
    md5(loan_type) as loan_product_key,
    loan_type as loan_product_code,
    'LENDING' as product_family
from {{ ref('stg_loan_account') }}
where loan_type is not null
{% if is_incremental() %}
  and md5(loan_type) not in (select loan_product_key from {{ this }})
{% endif %}
