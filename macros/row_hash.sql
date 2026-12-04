{# MD5 row hash: '|'-delimited, NULLs replaced with '~'. Matches the original STG_* load logic. #}
{% macro row_hash(columns) -%}
    md5(concat_ws('|'
    {%- for col in columns %},
        coalesce(to_varchar({{ col }}), '~')
    {%- endfor %}
    ))
{%- endmacro %}
