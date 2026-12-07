{{ config(alias='DIM_CAMPAIGN', unique_key='campaign_id') }}

select
    md5(to_varchar(campaign_id)) as campaign_key,
    campaign_id,
    campaign_name,
    campaign_type,
    start_date,
    end_date,
    _src_loaded_at
from {{ ref('stg_campaign') }}
where 1 = 1
{% if is_incremental() %}
  and _src_loaded_at > {{ edw_watermark() }}
{% endif %}
