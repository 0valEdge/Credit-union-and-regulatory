{{ config(alias='STG_LOAN_APPLICATION', unique_key='application_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_application') }}
    where application_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by application_id order by _loaded_at desc) = 1

)

select
    application_id as application_id,
    member_id as member_id,
    application_date as application_date,
    requested_amount as requested_amount,
    upper(nullif(trim(application_channel),'')) as application_channel,
    upper(nullif(trim(application_status),'')) as application_status,
    created_at as created_at,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'application_id',
        'member_id',
        'application_date',
        'requested_amount',
        'application_channel',
        'application_status',
        'created_at'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
