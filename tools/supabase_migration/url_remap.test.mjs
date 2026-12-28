import assert from 'node:assert/strict';
import { remapStorageUrl } from './url_remap.mjs';

const source = 'webzzasosevzymftgszn';
const target = 'abcdefghijklmnopqrst';
const sourcePublic = `https://${source}.supabase.co/storage/v1/object/public/avatars/u/photo.png`;
assert.deepEqual(remapStorageUrl(sourcePublic, source, target), {
  status: 'remapped_public_url',
  value: `https://${target}.supabase.co/storage/v1/object/public/avatars/u/photo.png`,
});
assert.equal(remapStorageUrl(`https://${source}.supabase.co.attacker.example/storage/v1/object/public/x`, source, target).status, 'unchanged');
assert.equal(remapStorageUrl(`https://${source}.supabase.co/storage/v1/object/sign/avatars/x?token=synthetic`, source, target).status, 'regenerate_signed_url');
assert.equal(remapStorageUrl('ordinary text with https://webzzasosevzymftgszn.supabase.co inside', source, target).status, 'unchanged');
assert.equal(remapStorageUrl(`https://${source}.supabase.co/storage/v1/object/authenticated/avatars/x`, source, target).status, 'review_private_url');
assert.throws(() => remapStorageUrl(sourcePublic, source, source));
