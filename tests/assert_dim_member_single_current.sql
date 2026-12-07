-- Every member must have exactly one current SCD2 version
select member_id, count(*) as current_versions
from {{ ref('dim_member') }}
where is_current
group by member_id
having count(*) <> 1
