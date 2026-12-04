{{ config(alias='STG_DIGITAL_PRODUCT_USAGE', unique_key='usage_id') }}

with source as (

    select *
    from {{ source('digital', 'digital_product_usage') }}
    where usage_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by usage_id order by _loaded_at desc) = 1

)

select
    usage_id as usage_id,
    member_id as member_id,
    nullif(trim(product_name),'') as product_name,
    usage_date as usage_date,
    usage_count as usage_count,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'usage_id',
        'member_id',
        'product_name',
        'usage_date',
        'usage_count'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
