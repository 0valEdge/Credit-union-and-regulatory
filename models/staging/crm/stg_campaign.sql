{{ config(alias='STG_CAMPAIGN', unique_key='campaign_id') }}

with source as (

    select *
    from {{ source('crm', 'campaign') }}
    where campaign_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by campaign_id order by _loaded_at desc) = 1

)

select
    campaign_id as campaign_id,
    nullif(trim(campaign_name),'') as campaign_name,
    upper(nullif(trim(campaign_type),'')) as campaign_type,
    start_date as start_date,
    end_date as end_date,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'campaign_id',
        'campaign_name',
        'campaign_type',
        'start_date',
        'end_date'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
