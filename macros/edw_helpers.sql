{# Snapshot date: defaults to CURRENT_DATE(); override for backfills with --vars '{snap_date: 2026-12-01}' #}
{% macro snap_date() -%}
    {%- if var('snap_date', none) -%}
        '{{ var('snap_date') }}'::date
    {%- else -%}
        current_date()
    {%- endif -%}
{%- endmacro %}

{# High-water mark of staging load time already processed into this EDW table #}
{% macro edw_watermark() -%}
    (select coalesce(max(_src_loaded_at), '1900-01-01'::timestamp) from {{ this }})
{%- endmacro %}
