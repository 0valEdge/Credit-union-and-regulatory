{#
  NCUA 5300 call report lines with subledger reconciliation amounts.
  SUBLEDGER_AMOUNT uses the latest loan / deposit snapshot on or before each reporting date.
  Rebuilt in full each run (table): every new daily snapshot can change the as-of subledger
  amount for existing reporting dates, and the table is small (dates x item codes).
#}
{{ config(alias='MART_NCUA_5300', materialized='table') }}

with reg as (

    select * from {{ ref('fact_regulatory_balance') }}

),

loan_totals as (

    select snapshot_date, sum(principal_balance) as principal
    from {{ ref('fact_loan_snapshot') }}
    group by snapshot_date

),

deposit_totals as (

    select snapshot_date, sum(ledger_balance) as ledger
    from {{ ref('fact_deposit_snapshot') }}
    where account_status = 'OPEN'
    group by snapshot_date

),

reporting_dates as (

    select distinct reporting_date from reg

),

-- latest snapshot on or before each reporting date
loan_asof as (

    select r.reporting_date, max(s.snapshot_date) as snapshot_date
    from reporting_dates r
    join loan_totals s on s.snapshot_date <= r.reporting_date
    group by r.reporting_date

),

deposit_asof as (

    select r.reporting_date, max(s.snapshot_date) as snapshot_date
    from reporting_dates r
    join deposit_totals s on s.snapshot_date <= r.reporting_date
    group by r.reporting_date

)

select
    r.reporting_date,
    r.regulatory_item_code,
    r.reported_amount,
    r.mapped_gl_account_count,
    r.approved_by,
    r.approval_date,
    case r.regulatory_item_code
        when 'TOTAL_LOANS' then ls.principal
        when 'TOTAL_DEPOSITS' then ds.ledger
    end as subledger_amount,
    current_timestamp()::timestamp_ntz as etl_loaded_at
from reg r
left join loan_asof la on la.reporting_date = r.reporting_date
left join loan_totals ls on ls.snapshot_date = la.snapshot_date
left join deposit_asof da on da.reporting_date = r.reporting_date
left join deposit_totals ds on ds.snapshot_date = da.snapshot_date
