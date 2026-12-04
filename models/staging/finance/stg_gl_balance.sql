{{ config(alias='STG_GL_BALANCE', unique_key='gl_balance_id') }}

with source as (

    select *
    from {{ source('finance', 'gl_balance') }}
    where gl_balance_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by gl_balance_id order by _loaded_at desc) = 1

)

select
    gl_balance_id as gl_balance_id,
    gl_account_id as gl_account_id,
    reporting_date as reporting_date,
    ending_balance as ending_balance,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'gl_balance_id',
        'gl_account_id',
        'reporting_date',
        'ending_balance'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
