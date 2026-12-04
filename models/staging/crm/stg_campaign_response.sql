 {{ config(alias='STG_CAMPAIGN_RESPONSE', unique_key='response_id') }}

with source as (

    select *
    from {{ source('crm', 'campaign_response') }}
    where response_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by response_id order by _loaded_at desc) = 1

)

select
    response_id as response_id,
    campaign_id as campaign_id,
    contact_id as contact_id,
    response_date as response_date,
    upper(nullif(trim(response_type),'')) as response_type,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'response_id',
        'campaign_id',
        'contact_id',
        'response_date',
        'response_type'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
