{{ config(alias='DIM_ACCOUNT_PRODUCT', unique_key='account_product_key') }}

select distinct
    md5(product_type) as account_product_key,
    product_type as account_product_code,
    'DEPOSIT' as product_family
from {{ ref('stg_share_account') }}
where product_type is not null
{% if is_incremental() %}
  and md5(product_type) not in (select account_product_key from {{ this }})
{% endif %}