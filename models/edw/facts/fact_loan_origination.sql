{#
  One application can have several fundings, so this uses delete+insert on application_id:
  every application touched in application, decision or funding staging since the last run
  is deleted and rebuilt in full.
#}
{{ config(alias='FACT_LOAN_ORIGINATION', incremental_strategy='delete+insert', unique_key='application_id') }}

with decisions as (

    select *
    from {{ ref('stg_underwriting_decision') }}
    qualify row_number() over (partition by application_id order by decision_date desc, decision_id desc) = 1

),

fundings as (

    select * from {{ ref('stg_loan_funding') }}

){% if is_incremental() %},

changed_applications as (

    select application_id from {{ ref('stg_loan_application') }} where _src_loaded_at > {{ edw_watermark() }}
    union
    select application_id from {{ ref('stg_underwriting_decision') }} where _src_loaded_at > {{ edw_watermark() }}
    union
    select application_id from {{ ref('stg_loan_funding') }} where _src_loaded_at > {{ edw_watermark() }}

){% endif %}

select
    a.application_id,
    a.member_id,
    a.application_date,
    a.application_channel,
    a.application_status,
    a.requested_amount,
    d.decision,
    d.decision_date,
    d.approved_amount,
    d.risk_grade,
    f.loan_id,
    f.funded_amount,
    f.funded_date,
    iff(d.decision = 'APPROVED', 1, 0) as is_approved,
    iff(coalesce(d.decisioned_flag, false), 1, 0) as is_decisioned,
    iff(f.funded_amount > 0, 1, 0) as is_funded,
    datediff(day, a.application_date, f.funded_date) as days_application_to_fund,
    datediff(day, d.decision_date, f.funded_date) as days_approval_to_fund,
    f.funded_date < d.decision_date as funded_before_approval,
    current_timestamp()::timestamp_ntz as etl_loaded_at,
    greatest(a._src_loaded_at,
             coalesce(d._src_loaded_at, a._src_loaded_at),
             coalesce(f._src_loaded_at, a._src_loaded_at)) as _src_loaded_at
from {{ ref('stg_loan_application') }} a
left join decisions d on d.application_id = a.application_id
left join fundings f on f.application_id = a.application_id
{% if is_incremental() %}
where a.application_id in (select application_id from changed_applications)
{% endif %}
