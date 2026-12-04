{{ config(alias='STG_GL_ACCOUNT_MASTER', unique_key='gl_account_id') }}

with source as (

    select *
    from {{ source('finance', 'gl_account_master') }}
    where gl_account_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by gl_account_id order by _loaded_at desc) = 1

)

select
    gl_account_id as gl_account_id,
    nullif(trim(gl_account_number),'') as gl_account_number,
    nullif(trim(account_description),'') as account_description,
    upper(nullif(trim(account_category),'')) as account_category,
    upper(nullif(trim(normal_balance),'')) as normal_balance,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'gl_account_id',
        'gl_account_number',
        'account_description',
        'account_category',
        'normal_balance'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
