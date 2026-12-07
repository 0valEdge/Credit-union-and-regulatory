{#
  Per-loan totals. Any loan touched in loan, payment or expense staging since the last run
  is recalculated from its full history (delete+insert on loan_id).
#}
{{ config(alias='FACT_LOAN_PROFITABILITY', incremental_strategy='delete+insert', unique_key='loan_id') }}

with payments as (

    select loan_id, sum(interest_paid) as interest_paid, max(_src_loaded_at) as _src_loaded_at
    from {{ ref('stg_loan_payment') }}
    group by loan_id

),

expenses as (

    select
        loan_id,
        sum(funding_cost) as funding_cost,
        sum(servicing_cost) as servicing_cost,
        sum(credit_loss) as credit_loss,
        max(_src_loaded_at) as _src_loaded_at
    from {{ ref('stg_loan_expense') }}
    group by loan_id

)

select
    l.loan_id,
    l.member_id,
    l.loan_type,
    l.principal_balance,
    l.interest_rate as contractual_rate,
    coalesce(p.interest_paid, 0) as realized_interest_income,
    coalesce(e.funding_cost, 0) as funding_cost,
    coalesce(e.servicing_cost, 0) as servicing_cost,
    coalesce(e.credit_loss, 0) as credit_loss,
    coalesce(p.interest_paid, 0) - coalesce(e.funding_cost, 0)
        - coalesce(e.servicing_cost, 0) - coalesce(e.credit_loss, 0) as net_profit,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    greatest(l._src_loaded_at,
             coalesce(p._src_loaded_at, l._src_loaded_at),
             coalesce(e._src_loaded_at, l._src_loaded_at)) as _src_loaded_at
from {{ ref('stg_loan_account') }} l
left join payments p on p.loan_id = l.loan_id
left join expenses e on e.loan_id = l.loan_id
where l._dq_status = 'VALID'
{% if is_incremental() %}
  and greatest(l._src_loaded_at,
               coalesce(p._src_loaded_at, l._src_loaded_at),
               coalesce(e._src_loaded_at, l._src_loaded_at)) > {{ edw_watermark() }}
{% endif %}
