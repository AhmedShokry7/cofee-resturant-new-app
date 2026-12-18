-- This hosted migration already ran and is preserved in the remote ledger statement history. On clean installs, 301 creates the delivery base objects and 305 applies the final security repair, so the earlier partial repair is a no-op.
DO $compatibility_noop$
BEGIN
  NULL;
END;
$compatibility_noop$;

