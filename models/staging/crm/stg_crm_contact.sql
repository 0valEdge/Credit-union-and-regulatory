{{ config(alias='STG_CRM_CONTACT', unique_key='contact_id') }}

with source as (

    select *
    from {{ source('crm', 'crm_contact') }}
    where contact_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by contact_id order by _loaded_at desc) = 1

)

select
    contact_id as contact_id,
    member_id as member_id,
    registration_date as registration_date,
    lower(nullif(trim(email),'')) as email,
    nullif(trim(phone),'') as phone,
    marketing_consent as marketing_consent,
    upper(nullif(trim(contact_status),'')) as contact_status,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'contact_id',
        'member_id',
        'registration_date',
        'email',
        'phone',
        'marketing_consent',
        'contact_status'
    ]) }} as _row_hash,
    'VALID' as _dq_status
from source
