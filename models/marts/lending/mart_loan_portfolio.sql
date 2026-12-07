{#
  Per snapshot date: incremental runs rebuild only the current snap_date; a full build loads every date in the EDW fact.
  The EDW fact only gets a new date when source data changed, so on no-change days this inserts nothing.
#}
{{ config(alias='MART_LOAN_PORTFOLIO', unique_key='snapshot_date') }}

select
    l.snapshot_date,
    l.loan_type,
    l.loan_status,
    case
        when l.days_past_due >= 90 then 'DPD_90_PLUS'
        when l.days_past_due >= 60 then 'DPD_60_89'
        when l.days_past_due >= 30 then 'DPD_30_59'
        when l.days_past_due >= 1 then 'DPD_1_29'
        else 'CURRENT'
    end as dpd_bucket,
    coalesce(c.is_nonaccrual, 0) as nonaccrual_flag,
    coalesce(c.is_default_by_classification, 0) as charged_off_flag,
    count(*) as loan_count,
    count_if(l.principal_balance > 0) as positive_balance_loan_count,
    sum(l.original_amount) as original_amount,
    sum(l.principal_balance) as principal_balance,
    sum(l.accrued_interest) as accrued_interest,
    sum(l.interest_rate * l.principal_balance) as interest_rate_x_principal,
    current_timestamp()::timestamp_ntz as etl_loaded_at
from {{ ref('fact_loan_snapshot') }} l
left join {{ ref('fact_credit_risk') }} c
  on c.loan_id = l.loan_id and c.snapshot_date = l.snapshot_date
{% if is_incremental() %}
where l.snapshot_date = {{ snap_date() }}
{% endif %}
group by 1, 2, 3, 4, 5, 6
