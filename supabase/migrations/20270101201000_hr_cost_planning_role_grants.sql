-- Cost planning is readable by owner and branch manager; row scope remains in
-- the read RPC and identity.can_manage_branch/hr.can_access_staff predicates.
begin;
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id
from identity.roles r
join identity.permissions p on p.code='hr.cost.read'
where r.code in ('owner','branch_manager')
on conflict do nothing;
commit;
