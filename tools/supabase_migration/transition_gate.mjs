// Evidence gate only. It never fences, restores, transfers, switches or deletes data.
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

export function evaluate(mode,evidence) {
  if(!['rehearsal','cutover','rollback'].includes(mode)) throw new Error('Unknown transition mode.');
  if(!evidence||typeof evidence!=='object'||Array.isArray(evidence)) throw new Error('Evidence is missing.');
  const failures=[];
  const required=(field,value=true)=>{if(evidence[field]!==value) failures.push(field);};
  required('source_project_ref','webzzasosevzymftgszn');
  if(!/^[a-z0-9]{20}$/.test(evidence.destination_project_ref??'')||evidence.destination_project_ref==='webzzasosevzymftgszn') failures.push('destination_project_ref');
  required('destination_region','eu-central-2');
  required('source_backup_complete');
  required('encrypted_recovery_set_on_d_verified');
  required('portable_key_envelope_recovery_verified');
  if(evidence.recovery_key_independent_custody_verified!==true&&evidence.off_device_backup_risk_explicitly_accepted!==true)failures.push('off_device_backup_custody_or_explicit_risk_acceptance');
  required('destination_extension_compatibility_verified');
  required('destination_side_effects_disabled');
  required('destination_database_atomic_restore_verified');
  for(const component of ['database_content','roles_and_grants','rls_and_functions','auth_users_hashes_identities','migration_history','storage_bytes_and_tombstones','vault_decryption','edge_bodies_and_secrets','realtime','configuration','cron_jobs'])
    if(evidence.parity?.[component]!==true) failures.push(`parity.${component}`);
  if(mode==='cutover') {
    required('source_app_shutdown_verified');
    required('source_background_writers_paused');
    required('source_write_quiescence_verified');
    required('webhook_delivery_paused_or_retargeted_safely');
    required('final_source_snapshot_complete');
    required('final_database_insert_update_delete_reconciled');
    required('final_storage_insert_update_delete_reconciled');
    required('final_auth_and_config_changes_reconciled');
    required('provider_credentials_and_integrations_verified');
    required('both_app_workflows_verified');
    required('both_app_releases_target_pinned_and_tested');
    required('source_and_destination_no_dual_writers');
    required('cutover_explicitly_approved');
  }
  if(mode==='rollback') {
    required('destination_server_side_write_fence_verified');
    required('destination_inflight_transactions_drained');
    required('webhook_intake_durable_and_idempotent');
    required('post_cutover_acknowledged_write_ledger_complete');
    required('reverse_inserts_updates_deletes_verified');
    required('reverse_auth_storage_and_tombstones_verified');
    required('reverse_payments_refunds_and_idempotency_verified');
    required('source_after_reverse_parity_verified');
    required('rollback_explicitly_approved');
  }
  return {status:failures.length?'blocked':'evidence_gate_passed',mode,missing_or_failed:failures,actions_performed:false};
}

if(process.argv[1]&&resolve(process.argv[1])===resolve(import.meta.filename)) {
  const mode=process.argv[2];
  const evidencePath=process.argv[3];
  if(!evidencePath) throw new Error('Private evidence file is required.');
  const evidence=JSON.parse(await readFile(resolve(evidencePath),'utf8'));
  const result=evaluate(mode,evidence);
  process.stdout.write(JSON.stringify(result)+'\n');
  if(result.status==='blocked') process.exitCode=2;
}
