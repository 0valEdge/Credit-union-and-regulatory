{{ config(alias='STG_DIGITAL_ACTIVITY', unique_key='activity_id') }}

with source as (

    select *
    from {{ source('digital', 'digital_activity') }}
    where activity_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by activity_id order by _loaded_at desc) = 1

)

select
    activity_id as activity_id,
    member_id as member_id,
    activity_date as activity_date,
    upper(nullif(trim(channel),'')) as channel,
    session_count as session_count,
    last_login_date as last_login_date,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'activity_id',
        'member_id',
        'activity_date',
        'channel',
        'session_count',
        'last_login_date'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
