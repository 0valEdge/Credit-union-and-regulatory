{{ config(
    alias='FACT_MEMBER_ACTIVITY',
    incremental_strategy='delete+insert',
    unique_key='snapshot_date',
    full_refresh=false
) }}
{# Daily snapshot, taken only when staging has new/updated rows since the last snapshot (snapshot_has_changes).
   Re-running the same day after new changes replaces that day's rows; history is kept (full_refresh disabled). #}

with accounts as (

    select
        member_id,
        count_if(account_status = 'OPEN') as open_accounts,
        sum(iff(account_status = 'OPEN', ledger_balance, 0)) as deposit_balance
    from {{ ref('stg_share_account') }}
    group by member_id

),

txns as (

    select
        sa.member_id,
        max(t.posting_date) as last_txn_date,
        count_if(t.posting_date >= dateadd(day, -365, {{ snap_date() }})) as txn_365d
    from {{ ref('stg_account_transaction') }} t
    join {{ ref('stg_share_account') }} sa on sa.account_id = t.account_id
    group by sa.member_id

),

digital as (

    select
        member_id,
        max(last_login_date) as last_login,
        sum(iff(activity_date >= dateadd(day, -365, {{ snap_date() }}), session_count, 0)) as sessions_365d
    from {{ ref('stg_digital_activity') }}
    group by member_id

),

crm as (

    select member_id, min(registration_date) as crm_registration_date
    from {{ ref('stg_crm_contact') }}
    where member_id is not null
    group by member_id

),

loans as (

    select member_id, count(*) as loans, sum(principal_balance) as loan_bal
    from {{ ref('stg_loan_account') }}
    where principal_balance > 0
    group by member_id

)

select
    {{ snap_date() }} as snapshot_date,
    m.member_id,
    dm.member_sk,
    m.membership_date,
    m.membership_status,
    m.termination_date,
    c.crm_registration_date,
    iff(c.member_id is not null, 1, 0) as has_crm_contact,
    iff(m.membership_status = 'ACTIVE', 1, 0) as is_active_ops,
    iff(t.last_txn_date >= dateadd(day, -90, {{ snap_date() }}), 1, 0) as is_active_mktg_90d,
    iff(coalesce(t.last_txn_date, '1900-01-01'::date) < dateadd(day, -90, {{ snap_date() }}), 1, 0) as is_dormant_mktg_90d,
    iff(coalesce(t.last_txn_date, '1900-01-01'::date) < dateadd(month, -12, {{ snap_date() }}), 1, 0) as is_dormant_ops_12m,
    iff(m.termination_date is not null, 1, 0) as is_churned_terminated,
    coalesce(a.open_accounts, 0) as open_account_count,
    coalesce(a.deposit_balance, 0) as total_relationship_balance,
    t.last_txn_date as last_transaction_date,
    coalesce(t.txn_365d, 0) as transaction_count_365d,
    g.last_login as last_digital_login_date,
    coalesce(g.sessions_365d, 0) as digital_sessions_365d,
    coalesce(l.loans, 0) as open_loan_count,
    coalesce(l.loan_bal, 0) as loan_balance,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    {{ staging_max_loaded_at() }} as _src_loaded_at
from {{ ref('stg_member_master') }} m
left join accounts a on a.member_id = m.member_id
left join txns t on t.member_id = m.member_id
left join digital g on g.member_id = m.member_id
left join crm c on c.member_id = m.member_id
left join loans l on l.member_id = m.member_id
left join {{ ref('dim_member') }} dm on dm.member_id = m.member_id and dm.is_current
where m._dq_status = 'VALID'
  and {{ snapshot_has_changes() }}
