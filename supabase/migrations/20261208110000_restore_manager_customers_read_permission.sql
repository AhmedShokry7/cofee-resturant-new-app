-- Migration 080 registered customers.read before migration 137 seeded roles,
-- so its manager role grant matched no rows on clean installs. Reconcile the
-- effective global-manager permission after the roles are present.
begin;

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  cross join identity.permissions p
 where r.code = 'manager'
   and p.code = 'customers.read'
on conflict do nothing;

notify pgrst, 'reload schema';
commit;
