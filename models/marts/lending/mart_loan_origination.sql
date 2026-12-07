{#
  Monthly funnel. Incremental runs recalculate only the application months that
  received new or changed rows in FACT_LOAN_ORIGINATION (delete+insert on application_month).
#}
{{ config(alias='MART_LOAN_ORIGINATION', unique_key='application_month') }}

select
    date_trunc('month', o.application_date) as application_month,
    coalesce(o.application_channel, 'UNKNOWN') as application_channel,
    coalesce(o.risk_grade, 'UNDECIDED') as risk_grade,
    count(*) as application_count,
    sum(o.is_decisioned) as decisioned_count,
    sum(o.is_approved) as approved_count,
    sum(o.is_funded) as funded_count,
    sum(o.requested_amount) as requested_amount,
    sum(coalesce(o.approved_amount, 0)) as approved_amount,
    sum(coalesce(o.funded_amount, 0)) as funded_amount,
    sum(o.days_application_to_fund) as sum_days_application_to_fund,
    count(o.days_application_to_fund) as application_to_fund_count,
    sum(o.days_approval_to_fund) as sum_days_approval_to_fund,
    count(o.days_approval_to_fund) as approval_to_fund_count,
    count_if(o.funded_before_approval) as funded_before_approval_count,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    max(o._src_loaded_at) as _src_loaded_at
from {{ ref('fact_loan_origination') }} o
{% if is_incremental() %}
where date_trunc('month', o.application_date) in (
    select date_trunc('month', application_date)
    from {{ ref('fact_loan_origination') }}
    where _src_loaded_at > {{ edw_watermark() }}
)
{% endif %}
group by 1, 2, 3
