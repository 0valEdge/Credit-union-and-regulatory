{{ config(
    alias='FACT_LOAN_SNAPSHOT',
    incremental_strategy='delete+insert',
    unique_key='snapshot_date',
    full_refresh=false
) }}
{# Daily snapshot, taken only when staging has new/updated rows since the last snapshot (snapshot_has_changes).
   Re-running the same day after new changes replaces that day's rows; history is kept (full_refresh disabled). #}

with payments as (

    select loan_id, max(payment_date) as last_payment_date, sum(principal_paid) as principal_paid
    from {{ ref('stg_loan_payment') }}
    where _dq_status = 'VALID'
    group by loan_id

),

schedule as (

    select loan_id, sum(unpaid_amount) as unpaid
    from {{ ref('stg_payment_schedule') }}
    group by loan_id

)

select
    {{ snap_date() }} as snapshot_date,
    l.loan_id,
    l.member_id,
    dm.member_sk,
    md5(l.loan_type) as loan_product_key,
    l.loan_type,
    l.loan_status,
    l.original_amount,
    l.principal_balance,
    l.accrued_interest,
    l.principal_balance + l.accrued_interest as total_receivable,
    l.interest_rate,
    l.days_past_due,
    case
        when l.days_past_due >= 90 or l.nonaccrual_flag then 'NONPERFORMING'
        when l.days_past_due >= 60 then 'DPD_60_89'
        when l.days_past_due >= 30 then 'DPD_30_59'
        else 'CURRENT'
    end as delinquency_bucket,
    iff(l.days_past_due >= 30, 1, 0) as is_delinq_30,
    iff(l.days_past_due >= 60, 1, 0) as is_delinq_60,
    iff(l.days_past_due >= 90, 1, 0) as is_delinq_90,
    iff(l.days_past_due >= 90 or l.nonaccrual_flag, 1, 0) as is_nonperforming,
    iff(l.loan_status = 'OPEN', 1, 0) as is_active_status,
    iff(l.principal_balance > 0, 1, 0) as is_active_balance,
    dm.member_sk is null as is_orphan_member,
    p.last_payment_date,
    coalesce(p.principal_paid, 0) as lifetime_principal_paid,
    coalesce(s.unpaid, 0) as unpaid_scheduled_amount,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    {{ staging_max_loaded_at() }} as _src_loaded_at
from {{ ref('stg_loan_account') }} l
left join payments p on p.loan_id = l.loan_id
left join schedule s on s.loan_id = l.loan_id
left join {{ ref('dim_member') }} dm on dm.member_id = l.member_id and dm.is_current
where l._dq_status = 'VALID'
  and {{ snapshot_has_changes() }}
