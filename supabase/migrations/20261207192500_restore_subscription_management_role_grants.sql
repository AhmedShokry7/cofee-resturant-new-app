-- Migration 074 seeds this permission before reference-data migration 137
-- creates the built-in roles on clean installs. Restore the intended role
-- mapping after those roles exist. Owner remains implicit in has_permission.
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  join identity.permissions p on p.code = 'subscriptions.manage'
 where r.code in ('manager', 'branch_manager')
on conflict do nothing;
