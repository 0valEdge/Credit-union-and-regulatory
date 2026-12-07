{# Snapshot date: defaults to CURRENT_DATE(); override for backfills with --vars '{snap_date: 2026-12-01}' #}
{% macro snap_date() -%}
    {%- if var('snap_date', none) -%}
        '{{ var('snap_date') }}'::date
    {%- else -%}
        current_date()
    {%- endif -%}
{%- endmacro %}

{#
  High-water mark of staging load time already processed into this table.
  If the existing table has no _SRC_LOADED_AT column yet (created before it was added),
  everything is treated as new for this run; on_schema_change then adds the column.
#}
{% macro edw_watermark() -%}
    {%- set has_col = false -%}
    {%- if execute and is_incremental() -%}
        {%- for col in adapter.get_columns_in_relation(this) -%}
            {%- if col.name | upper == '_SRC_LOADED_AT' -%}{%- set has_col = true -%}{%- endif -%}
        {%- endfor -%}
    {%- endif -%}
    {%- if has_col -%}
        (select coalesce(max(wm._src_loaded_at), '1900-01-01'::timestamp) from {{ this }} wm)
    {%- else -%}
        '1900-01-01'::timestamp
    {%- endif -%}
{%- endmacro %}

{# Latest load time across ALL staging tables: the shared "has anything changed?" signal. #}
{% macro staging_max_loaded_at() -%}
    (
        select max(loaded_at) from (
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_account_hold') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_account_transaction') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_campaign') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_campaign_response') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_collection_activity') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_credit_bureau_score') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_crm_contact') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_deposit_interest') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_digital_activity') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_digital_product_usage') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_gl_account_master') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_gl_balance') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_income_statement_line') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_account') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_application') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_chargeoff') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_expense') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_funding') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_payment') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_recovery') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_loan_status_history') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_member_master') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_payment_schedule') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_regulatory_account_mapping') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_share_account') }}
        union all
        select max(_src_loaded_at) as loaded_at from {{ ref('stg_underwriting_decision') }}
        )
    )
{%- endmacro %}

{#
  Change gate for daily snapshot tables. TRUE when staging received new or updated rows
  since this table's last snapshot, or when the table is being built for the first time.
  With no changes the model returns zero rows, so delete+insert inserts nothing.
#}
{% macro snapshot_has_changes() -%}
    {%- if is_incremental() -%}
        {{ staging_max_loaded_at() }} > {{ edw_watermark() }}
    {%- else -%}
        true
    {%- endif -%}
{%- endmacro %}
