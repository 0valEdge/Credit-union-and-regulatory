{{ config(severity='warn') }}
-- Lists every staging row flagged with a non-VALID _dq_status
select 'stg_member_master' as model_name, to_varchar(member_id) as record_id, _dq_status from {{ ref('stg_member_master') }} where _dq_status <> 'VALID'
union all
select 'stg_share_account' as model_name, to_varchar(account_id) as record_id, _dq_status from {{ ref('stg_share_account') }} where _dq_status <> 'VALID'
union all
select 'stg_account_hold' as model_name, to_varchar(hold_id) as record_id, _dq_status from {{ ref('stg_account_hold') }} where _dq_status <> 'VALID'
union all
select 'stg_loan_account' as model_name, to_varchar(loan_id) as record_id, _dq_status from {{ ref('stg_loan_account') }} where _dq_status <> 'VALID'
union all
select 'stg_loan_payment' as model_name, to_varchar(payment_id) as record_id, _dq_status from {{ ref('stg_loan_payment') }} where _dq_status <> 'VALID'
union all
select 'stg_credit_bureau_score' as model_name, to_varchar(score_id) as record_id, _dq_status from {{ ref('stg_credit_bureau_score') }} where _dq_status <> 'VALID'
union all
select 'stg_loan_recovery' as model_name, to_varchar(recovery_id) as record_id, _dq_status from {{ ref('stg_loan_recovery') }} where _dq_status <> 'VALID'
