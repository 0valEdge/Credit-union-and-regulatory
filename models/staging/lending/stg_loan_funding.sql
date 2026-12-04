{{ config(alias='STG_LOAN_FUNDING', unique_key='funding_id') }}

with source as (

    select *
    from {{ source('lending', 'loan_funding') }}
    where funding_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by funding_id order by _loaded_at desc) = 1

)

select
    funding_id as funding_id,
    application_id as application_id,
    loan_id as loan_id,
    funded_amount as funded_amount,
    funded_date as funded_date,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'funding_id',
        'application_id',
        'loan_id',
        'funded_amount',
        'funded_date'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
