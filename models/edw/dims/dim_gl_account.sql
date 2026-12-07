{{ config(alias='DIM_GL_ACCOUNT', unique_key='gl_account_id') }}

select
    md5(to_varchar(gl_account_id)) as gl_account_key,
    gl_account_id,
    gl_account_number,
    account_description,
    account_category,
    normal_balance,
    _src_loaded_at
from {{ ref('stg_gl_account_master') }}
where 1 = 1
{% if is_incremental() %}
  and _src_loaded_at > {{ edw_watermark() }}
{% endif %}
