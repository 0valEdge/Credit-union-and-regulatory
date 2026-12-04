{{ config(alias='STG_LOAN_STATUS_HISTORY', unique_key='status_history_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_status_history') }}
    where status_history_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by status_history_id order by _loaded_at desc) = 1

)

select
    status_history_id as status_history_id,
    loan_id as loan_id,
    upper(nullif(trim(status),'')) as status,
    effective_date as effective_date,
    nonaccrual_flag as nonaccrual_flag,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'status_history_id',
        'loan_id',
        'status',
        'effective_date',
        'nonaccrual_flag'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
