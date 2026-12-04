{{ config(alias='STG_COLLECTION_ACTIVITY', unique_key='activity_id') }}

with source as (

    select *
    from {{ source('lending', 'collection_activity') }}
    where activity_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by activity_id order by _loaded_at desc) = 1

)

select
    activity_id as activity_id,
    loan_id as loan_id,
    activity_date as activity_date,
    upper(nullif(trim(collection_status),'')) as collection_status,
    nullif(trim(collector_id),'') as collector_id,
    nullif(trim(notes),'') as notes,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'activity_id',
        'loan_id',
        'activity_date',
        'collection_status',
        'collector_id',
        'notes'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
