{#
  Current profitability stamped with snap_date. FACT_LOAN_PROFITABILITY holds no history,
  so past dates cannot be rebuilt: full_refresh is disabled to protect them.
  A new snapshot is taken only when staging has new/updated rows (snapshot_has_changes).
#}
{{ config(alias='MART_LOAN_PROFITABILITY', unique_key='snapshot_date', full_refresh=false) }}

select
    {{ snap_date() }} as snapshot_date,
    p.loan_type,
    count(*) as loan_count,
    sum(p.principal_balance) as principal_balance,
    sum(p.contractual_rate * p.principal_balance) as interest_rate_x_principal,
    sum(p.realized_interest_income) as realized_interest_income,
    sum(p.funding_cost) as funding_cost,
    sum(p.servicing_cost) as servicing_cost,
    sum(p.credit_loss) as credit_loss,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    {{ staging_max_loaded_at() }} as _src_loaded_at
from {{ ref('fact_loan_profitability') }} p
where {{ snapshot_has_changes() }}
group by 1, 2
