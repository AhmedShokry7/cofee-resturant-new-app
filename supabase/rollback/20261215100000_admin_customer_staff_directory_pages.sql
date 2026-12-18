-- Rollback for 20261215100000_admin_customer_staff_directory_pages.sql.
-- This only removes the two directory read RPCs introduced by that migration.
-- The deployed Admin client falls back to existing permission-checked RPCs.

drop function if exists public.admin_customer_directory(text, text, integer, integer);
drop function if exists public.admin_staff_directory(text, text, text[], text[], text[], integer, integer);

notify pgrst, 'reload schema';
