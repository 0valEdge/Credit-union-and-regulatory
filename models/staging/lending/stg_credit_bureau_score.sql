{{ config(alias='STG_CREDIT_BUREAU_SCORE', unique_key='score_id') }}

with source as (

    select *
    from {{ source('lending', 'credit_bureau_score') }}
    where score_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by score_id order by _loaded_at desc) = 1

)

select
    score_id as score_id,
    member_id as member_id,
    score as score,
    upper(nullif(trim(score_model),'')) as score_model,
    score_date as score_date,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'score_id',
        'member_id',
        'score',
        'score_model',
        'score_date'
    ]) }} as _row_hash,
    case
        when score not between 300 and 850 then 'SCORE_OUT_OF_RANGE'
        else 'VALID'
    end as _dq_status
from source
