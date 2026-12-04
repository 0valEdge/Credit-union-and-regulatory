{{ config(alias='STG_REGULATORY_ACCOUNT_MAPPING', unique_key='mapping_id') }}

with source as (

    select *
    from {{ source('finance', 'regulatory_account_mapping') }}
    where mapping_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by mapping_id order by _loaded_at desc) = 1

)

select
    mapping_id as mapping_id,
    gl_account_id as gl_account_id,
    upper(nullif(trim(regulatory_item_code),'')) as regulatory_item_code,
    sign_factor as sign_factor,
    effective_date as effective_date,
    expiration_date as expiration_date,
    nullif(trim(approved_by),'') as approved_by,
    approval_date as approval_date,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'mapping_id',
        'gl_account_id',
        'regulatory_item_code',
        'sign_factor',
        'effective_date',
        'expiration_date',
        'approved_by',
        'approval_date'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
