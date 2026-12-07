{{ config(
    alias='FACT_DEPOSIT_SNAPSHOT',
    incremental_strategy='delete+insert',
    unique_key='snapshot_date',
    full_refresh=false
) }}
{# Daily snapshot, taken only when staging has new/updated rows since the last snapshot (snapshot_has_changes).
   Re-running the same day after new changes replaces that day's rows; history is kept (full_refresh disabled). #}

with holds as (

    select account_id, sum(hold_amount) as hold_amt
    from {{ ref('stg_account_hold') }}
    where _dq_status = 'VALID'
      and hold_start_date <= {{ snap_date() }}
      and hold_expiration_date >= {{ snap_date() }}
    group by account_id

),

interest as (

    select account_id, sum(interest_paid) as int_paid
    from {{ ref('stg_deposit_interest') }}
    group by account_id

)

select
    {{ snap_date() }} as snapshot_date,
    a.account_id,
    a.member_id,
    dm.member_sk,
    md5(a.product_type) as account_product_key,
    a.product_type,
    a.account_status,
    a.ledger_balance,
    a.available_balance as source_available_balance,
    coalesce(h.hold_amt, 0) as active_hold_amount,
    a.ledger_balance - coalesce(h.hold_amt, 0) as calc_available_balance,
    coalesce(i.int_paid, 0) as interest_paid_ltd,
    a.interest_rate,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    {{ staging_max_loaded_at() }} as _src_loaded_at
from {{ ref('stg_share_account') }} a
left join holds h on h.account_id = a.account_id
left join interest i on i.account_id = a.account_id
left join {{ ref('dim_member') }} dm on dm.member_id = a.member_id and dm.is_current
where a._dq_status = 'VALID'
  and {{ snapshot_has_changes() }}
