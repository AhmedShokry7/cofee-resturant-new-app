// Pure URL decision helper. Database writes require a separately approved migration.
export function remapStorageUrl(value, sourceRef, targetRef) {
  if (typeof value !== 'string') return { status: 'unchanged', value };
  if (sourceRef !== 'webzzasosevzymftgszn' || !/^[a-z0-9]{20}$/.test(targetRef) || targetRef === sourceRef) throw new Error('Project identity mismatch.');
  let url;
  try { url = new URL(value); } catch { return { status: 'unchanged', value }; }
  if (url.protocol !== 'https:' || url.hostname !== `${sourceRef}.supabase.co`) return { status: 'unchanged', value };
  if (!url.pathname.startsWith('/storage/v1/object/')) return { status: 'unchanged', value };
  if (url.pathname.startsWith('/storage/v1/object/sign/') || url.searchParams.has('token')) return { status: 'regenerate_signed_url', value };
  if (!url.pathname.startsWith('/storage/v1/object/public/')) return { status: 'review_private_url', value };
  url.hostname = `${targetRef}.supabase.co`;
  return { status: 'remapped_public_url', value: url.toString() };
}
