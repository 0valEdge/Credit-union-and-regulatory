{{ config(
    alias='FACT_CREDIT_RISK',
    incremental_strategy='delete+insert',
    unique_key='snapshot_date',
    full_refresh=false
) }}
{# Daily snapshot, taken only when staging has new/updated rows since the last snapshot (snapshot_has_changes).
   Re-running the same day after new changes replaces that day's rows; history is kept (full_refresh disabled). #}

with chargeoffs as (

    select loan_id, sum(chargeoff_amount) as chargeoff
    from {{ ref('stg_loan_chargeoff') }}
    group by loan_id

),

recoveries as (

    select loan_id, sum(recovery_amount) as recovery
    from {{ ref('stg_loan_recovery') }}
    where _dq_status = 'VALID'
    group by loan_id

),

scores as (

    select *
    from {{ ref('stg_credit_bureau_score') }}
    where _dq_status = 'VALID'
    qualify row_number() over (partition by member_id order by score_date desc, score_id desc) = 1

),

collections as (

    select *
    from {{ ref('stg_collection_activity') }}
    qualify row_number() over (partition by loan_id order by activity_date desc, activity_id desc) = 1

),

decisions as (

    select *
    from {{ ref('stg_underwriting_decision') }}
    qualify row_number() over (partition by application_id order by decision_date desc, decision_id desc) = 1

)

select
    {{ snap_date() }} as snapshot_date,
    l.loan_id,
    l.member_id,
    l.loan_type,
    l.principal_balance,
    l.principal_balance + l.accrued_interest as total_receivable,
    l.days_past_due,
    iff(l.days_past_due >= 90 or l.nonaccrual_flag, 1, 0) as is_nonperforming,
    iff(l.nonaccrual_flag, 1, 0) as is_nonaccrual,
    iff(l.days_past_due >= 90, 1, 0) as is_default_by_dpd,
    iff(l.charged_off_flag, 1, 0) as is_default_by_classification,
    coalesce(c.chargeoff, 0) as gross_chargeoff_amount,
    coalesce(r.recovery, 0) as recovery_amount,
    coalesce(c.chargeoff, 0) - coalesce(r.recovery, 0) as net_chargeoff_amount,
    s.score as latest_credit_score,
    s.score_model as latest_score_model,
    s.score_date as latest_score_date,
    datediff(day, s.score_date, {{ snap_date() }}) as score_age_days,
    iff(s.score < 600, 1, 0) as is_high_risk_score,
    u.risk_grade as latest_risk_grade,
    iff(u.risk_grade in ('D', 'E'), 1, 0) as is_high_risk_grade,
    ca.collection_status as latest_collection_status,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    {{ staging_max_loaded_at() }} as _src_loaded_at
from {{ ref('stg_loan_account') }} l
left join chargeoffs c on c.loan_id = l.loan_id
left join recoveries r on r.loan_id = l.loan_id
left join scores s on s.member_id = l.member_id
left join collections ca on ca.loan_id = l.loan_id
left join decisions u on u.application_id = l.application_id
where l._dq_status = 'VALID'
  and {{ snapshot_has_changes() }}
