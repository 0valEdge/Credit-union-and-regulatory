{#
  SCD Type 2 for members, managed by dbt (`dbt snapshot` / `dbt build`).
  A new version is created whenever _ROW_HASH changes; the previous one gets EFFECTIVE_TO.
  Only VALID staging rows are tracked, same as the original logic.
#}
{% snapshot snap_member %}

{{ config(
    alias='SNAP_MEMBER',
    unique_key='member_id',
    strategy='check',
    check_cols=['_row_hash'],
    snapshot_meta_column_names={
        'dbt_valid_from': 'effective_from',
        'dbt_valid_to': 'effective_to',
        'dbt_scd_id': 'member_scd_id',
        'dbt_updated_at': 'snapshot_updated_at'
    }
) }}

select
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
    _row_hash
from {{ ref('stg_member_master') }}
where _dq_status = 'VALID'

{% endsnapshot %}
