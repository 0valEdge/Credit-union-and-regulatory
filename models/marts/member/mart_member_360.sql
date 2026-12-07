{#
  Per snapshot date: incremental runs rebuild only the current snap_date; a full build loads every date in the EDW fact.
  The EDW fact only gets a new date when source data changed, so on no-change days this inserts nothing.
#}
{{ config(alias='MART_MEMBER_360', unique_key='snapshot_date') }}

with credit_scores as (

    select member_id, score
    from {{ ref('stg_credit_bureau_score') }}
    where _dq_status = 'VALID'
    qualify row_number() over (partition by member_id order by score_date desc, score_id desc) = 1

),

loan_interest as (

    select l.member_id, sum(p.interest_paid) as interest
    from {{ ref('fact_loan_payment') }} p
    join {{ ref('stg_loan_account') }} l on l.loan_id = p.loan_id
    group by l.member_id

),

deposit_interest as (

    -- per snapshot date, so a full build gets the right value for every date
    select snapshot_date, member_id, sum(interest_paid_ltd) as interest
    from {{ ref('fact_deposit_snapshot') }}
    {% if is_incremental() %}
    where snapshot_date = {{ snap_date() }}
    {% endif %}
    group by snapshot_date, member_id

),

consent as (

    select member_id, boolor_agg(marketing_consent) as consent
    from {{ ref('stg_crm_contact') }}
    where member_id is not null
    group by member_id

)

select
    m.snapshot_date,
    m.member_id,
    dm.member_segment,
    m.membership_date,
    m.membership_status,
    m.open_account_count,
    m.total_relationship_balance as deposit_balance,
    m.open_loan_count,
    m.loan_balance,
    m.last_transaction_date,
    m.last_digital_login_date,
    cs.score as latest_credit_score,
    coalesce(pi.interest, 0) as loan_interest_income_ltd,
    coalesce(di.interest, 0) as deposit_interest_expense_ltd,
    cc.consent as marketing_consent,
    current_timestamp()::timestamp_ntz as etl_loaded_at
from {{ ref('fact_member_activity') }} m
left join {{ ref('dim_member') }} dm on dm.member_sk = m.member_sk
left join credit_scores cs on cs.member_id = m.member_id
left join loan_interest pi on pi.member_id = m.member_id
left join deposit_interest di on di.member_id = m.member_id and di.snapshot_date = m.snapshot_date
left join consent cc on cc.member_id = m.member_id
{% if is_incremental() %}
where m.snapshot_date = {{ snap_date() }}
{% endif %}
