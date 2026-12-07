{#
  Per snapshot date: incremental runs rebuild only the current snap_date; a full build loads every date in the EDW fact.
  The EDW fact only gets a new date when source data changed, so on no-change days this inserts nothing.
#}
{{ config(alias='MART_MEMBER_ACTIVITY', unique_key='snapshot_date') }}

select
    m.snapshot_date,
    m.member_id,
    dm.member_segment,
    m.membership_date,
    m.membership_status,
    m.termination_date,
    m.crm_registration_date,
    m.has_crm_contact,
    m.last_transaction_date,
    m.transaction_count_365d,
    m.last_digital_login_date,
    m.digital_sessions_365d,
    m.open_account_count,
    m.total_relationship_balance as deposit_balance,
    m.open_loan_count,
    m.loan_balance,
    current_timestamp()::timestamp_ntz as etl_loaded_at
from {{ ref('fact_member_activity') }} m
left join {{ ref('dim_member') }} dm on dm.member_sk = m.member_sk
{% if is_incremental() %}
where m.snapshot_date = {{ snap_date() }}
{% endif %}
