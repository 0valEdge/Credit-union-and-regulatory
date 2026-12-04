{{ config(alias='STG_UNDERWRITING_DECISION', unique_key='decision_id') }}

with source as (

    select *
    from {{ source('lending', 'underwriting_decision') }}
    where decision_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by decision_id order by _loaded_at desc) = 1

)

select
    decision_id as decision_id,
    application_id as application_id,
    upper(nullif(trim(decision),'')) as decision,
    decision_date as decision_date,
    approved_amount as approved_amount,
    upper(nullif(trim(risk_grade),'')) as risk_grade,
    decisioned_flag as decisioned_flag,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'decision_id',
        'application_id',
        'decision',
        'decision_date',
        'approved_amount',
        'risk_grade',
        'decisioned_flag'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
