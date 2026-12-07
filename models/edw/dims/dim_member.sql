{#
  Member dimension (SCD Type 2) presented over the dbt snapshot SNAP_MEMBER.
  MEMBER_SK: integer surrogate key, numbered in version order (effective_from, member_id).
  New versions always get a later effective_from, so existing keys do not change.
#}
{{ config(alias='DIM_MEMBER', materialized='table') }}

select
    row_number() over (order by effective_from, member_id) as member_sk,
    member_id,
    member_number,
    first_name,
    last_name,
    date_of_birth,
    email,
    phone,
    membership_date,
    membership_status,
    termination_date,
    member_segment,
    _row_hash as row_hash,
    effective_from,
    effective_to,
    effective_to is null as is_current,
    member_scd_id
from {{ ref('snap_member') }}
