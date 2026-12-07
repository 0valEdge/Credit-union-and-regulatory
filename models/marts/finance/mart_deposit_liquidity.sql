{#
  Per snapshot date: incremental runs rebuild only the current snap_date; a full build loads every date in the EDW fact.
  The EDW fact only gets a new date when source data changed, so on no-change days this inserts nothing.
#}
{{ config(alias='MART_DEPOSIT_LIQUIDITY', unique_key='snapshot_date') }}

select
    a.snapshot_date,
    a.account_id,
    a.member_id,
    a.product_type,
    a.account_status,
    a.ledger_balance,
    a.source_available_balance,
    a.active_hold_amount,
    a.interest_paid_ltd,
    a.interest_rate,
    current_timestamp()::timestamp_ntz as etl_loaded_at
from {{ ref('fact_deposit_snapshot') }} a
{% if is_incremental() %}
where a.snapshot_date = {{ snap_date() }}
{% endif %}
