import assert from 'node:assert/strict';
import { test } from 'node:test';
import { evaluate } from './transition_gate.mjs';

const parity=Object.fromEntries(['database_content','roles_and_grants','rls_and_functions','auth_users_hashes_identities','migration_history','storage_bytes_and_tombstones','vault_decryption','edge_bodies_and_secrets','realtime','configuration','cron_jobs'].map(name=>[name,true]));
const base={source_project_ref:'webzzasosevzymftgszn',destination_project_ref:'abcdefghijklmnopqrst',destination_region:'eu-central-2',source_backup_complete:true,encrypted_recovery_set_on_d_verified:true,portable_key_envelope_recovery_verified:true,recovery_key_independent_custody_verified:false,off_device_backup_risk_explicitly_accepted:true,destination_extension_compatibility_verified:true,destination_side_effects_disabled:true,destination_database_atomic_restore_verified:true,parity};
test('rehearsal requires every managed and security component',()=>{
  assert.equal(evaluate('rehearsal',base).status,'evidence_gate_passed');
  const result=evaluate('rehearsal',{...base,parity:{...parity,vault_decryption:false}});
  assert.deepEqual(result.missing_or_failed,['parity.vault_decryption']);
});
test('cutover blocks missing prelaunch shutdown, delete reconciliation and approval',()=>{
  const result=evaluate('cutover',base);
  for(const name of ['source_app_shutdown_verified','source_write_quiescence_verified','final_database_insert_update_delete_reconciled','final_storage_insert_update_delete_reconciled','provider_credentials_and_integrations_verified','both_app_workflows_verified','cutover_explicitly_approved']) assert.ok(result.missing_or_failed.includes(name));
});
test('explicitly accepted off-device risk needs verified local recovery',()=>{
  assert.equal(evaluate('rehearsal',base).status,'evidence_gate_passed');
  assert.ok(evaluate('rehearsal',{...base,off_device_backup_risk_explicitly_accepted:false}).missing_or_failed.includes('off_device_backup_custody_or_explicit_risk_acceptance'));
  assert.ok(evaluate('rehearsal',{...base,portable_key_envelope_recovery_verified:false}).missing_or_failed.includes('portable_key_envelope_recovery_verified'));
});
test('rollback blocks acknowledged writes without proven reverse transfer',()=>{
  const result=evaluate('rollback',{...base,destination_server_side_write_fence_verified:true,post_cutover_acknowledged_write_ledger_complete:true});
  for(const name of ['reverse_inserts_updates_deletes_verified','reverse_auth_storage_and_tombstones_verified','reverse_payments_refunds_and_idempotency_verified','rollback_explicitly_approved']) assert.ok(result.missing_or_failed.includes(name));
  assert.equal(result.actions_performed,false);
});
test('rejects source as destination',()=>{
  assert.ok(evaluate('rehearsal',{...base,destination_project_ref:base.source_project_ref}).missing_or_failed.includes('destination_project_ref'));
});
