{#
  Per snapshot date: incremental runs rebuild only the current snap_date; a full build loads every date in the EDW fact.
  The EDW fact only gets a new date when source data changed, so on no-change days this inserts nothing.
#}
{{ config(alias='MART_CREDIT_RISK', unique_key='snapshot_date') }}

select
    c.snapshot_date,
    c.loan_type,
    case
        when c.days_past_due >= 90 then 'DPD_90_PLUS'
        when c.days_past_due >= 60 then 'DPD_60_89'
        when c.days_past_due >= 30 then 'DPD_30_59'
        when c.days_past_due >= 1 then 'DPD_1_29'
        else 'CURRENT'
    end as dpd_bucket,
    c.is_nonaccrual as nonaccrual_flag,
    c.is_default_by_classification as charged_off_flag,
    case
        when c.latest_credit_score is null then 'NO_SCORE'
        when c.latest_credit_score < 600 then 'BELOW_600'
        when c.latest_credit_score < 680 then '600_679'
        when c.latest_credit_score < 740 then '680_739'
        else '740_PLUS'
    end as credit_score_band,
    case
        when c.latest_credit_score is null then 'NO_SCORE'
        when c.score_age_days <= 180 then 'DAYS_0_180'
        when c.score_age_days <= 365 then 'DAYS_181_365'
        else 'OVER_365'
    end as score_age_bucket,
    coalesce(c.latest_risk_grade, 'UNGRADED') as risk_grade,
    coalesce(c.latest_collection_status, 'NONE') as collection_status,
    count(*) as loan_count,
    sum(c.principal_balance) as principal_balance,
    sum(c.total_receivable - c.principal_balance) as accrued_interest,
    sum(c.gross_chargeoff_amount) as gross_chargeoff_amount,
    sum(c.recovery_amount) as recovery_amount,
    sum(c.latest_credit_score) as sum_credit_score,
    count(c.latest_credit_score) as scored_loan_count,
    current_timestamp()::timestamp_ntz as etl_loaded_at
from {{ ref('fact_credit_risk') }} c
{% if is_incremental() %}
where c.snapshot_date = {{ snap_date() }}
{% endif %}
group by 1, 2, 3, 4, 5, 6, 7, 8, 9
