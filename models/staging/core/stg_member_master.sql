{{ config(alias='STG_MEMBER_MASTER', unique_key='member_id') }}

with source as (

    select *
    from {{ source('core', 'member_master') }}
    where member_id is not null
    {% if is_incremental() %}
      -- only rows loaded after the latest one already in staging
      and _loaded_at > (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}
    qualify row_number() over (partition by member_id order by _loaded_at desc) = 1

)

select
    member_id as member_id,
    nullif(trim(member_number),'') as member_number,
    nullif(trim(first_name),'') as first_name,
    nullif(trim(last_name),'') as last_name,
    date_of_birth as date_of_birth,
    lower(nullif(trim(email),'')) as email,
    nullif(trim(phone),'') as phone,
    membership_date as membership_date,
    upper(nullif(trim(membership_status),'')) as membership_status,
    termination_date as termination_date,
    upper(nullif(trim(member_segment),'')) as member_segment,
    created_at as created_at,
    updated_at as updated_at,
    _loaded_at as _src_loaded_at,
    {{ row_hash([
        'member_id',
        'member_number',
        'first_name',
        'last_name',
        'date_of_birth',
        'email',
        'phone',
        'membership_date',
        'membership_status',
        'termination_date',
        'member_segment',
        'created_at',
        'updated_at'
    ]) }} as _row_hash,
    case
        when membership_date > current_date() then 'FUTURE_MEMBERSHIP_DATE'
        when termination_date < membership_date then 'TERMINATION_BEFORE_MEMBERSHIP'
        else 'VALID'
    end as _dq_status
from source
