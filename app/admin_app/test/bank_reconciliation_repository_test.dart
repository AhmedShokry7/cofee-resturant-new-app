import 'dart:convert';

import 'package:admin_app/features/payments/data/repositories/bank_reconciliation_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'repository sends bank actions to the authenticated RPC contracts',
    () async {
      final calls = <String, Map<String, dynamic>>{};
      final client = SupabaseClient(
        'https://fixture.supabase.co',
        'fixture-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          final rpc = request.url.pathSegments.last;
          expect(request.method, 'POST');
          calls[rpc] = jsonDecode(request.body) as Map<String, dynamic>;
          final response = switch (rpc) {
            'admin_import_bank_statement' => {
              'import_id': 'import-1',
              'duplicate_file': false,
              'rows': 1,
              'duplicate_rows': 0,
            },
            'admin_bank_reconciliation_report' => {
              'rows': [],
              'summary_by_currency': [],
            },
            'admin_bank_reconciliation_candidates' => [
              {
                'settlement_id': 'settlement-1',
                'source_label': 'provider_settlement_not_bank_confirmation',
              },
            ],
            'admin_propose_bank_match' => {
              'match_id': 'match-1',
              'status': 'pending_approval',
            },
            'admin_review_bank_match' => {
              'match_id': 'match-1',
              'status': 'approved',
            },
            'admin_mark_bank_discrepancy' => {
              'bank_line_id': 'line-1',
              'status': 'discrepancy',
            },
            'admin_bank_reconciliation_audit' => [],
            _ => throw StateError('Unexpected RPC $rpc'),
          };
          return http.Response(jsonEncode(response), 200, request: request);
        }),
      );
      addTearDown(client.dispose);
      final repository = BankReconciliationRepository(client: client);

      final imported = await repository.importStatement(
        accountKey: '  operating  ',
        fileName: 'fixture.csv',
        sha256: 'a' * 64,
        rows: const [
          {'row_number': 2, 'amount_minor': 1234},
        ],
      );
      final report = await repository.loadReport(
        from: DateTime.utc(2026, 12, 1),
        toExclusive: DateTime.utc(2027, 1, 1),
        branchId: 'branch-1',
        limit: 20,
        offset: 40,
      );
      final candidates = await repository.loadCandidates('line-1');
      final proposal = await repository.proposeMatch(
        bankLineId: 'line-1',
        expectedVersion: 3,
        allocations: const [
          {'settlement_id': 'settlement-1', 'allocated_minor': 1234},
        ],
        reason: 'Synthetic approval workflow',
      );
      final review = await repository.reviewMatch(
        matchId: 'match-1',
        approve: true,
        reason: 'Independent second reviewer',
      );
      await repository.markDiscrepancy(
        bankLineId: 'line-1',
        expectedVersion: 4,
        reason: 'Synthetic unresolved bank fee',
      );
      final audit = await repository.loadAudit('line-1');

      expect(imported['duplicate_file'], isFalse);
      expect(report['rows'], isEmpty);
      expect(
        candidates.single['source_label'],
        'provider_settlement_not_bank_confirmation',
      );
      expect(proposal['status'], 'pending_approval');
      expect(review['status'], 'approved');
      expect(audit, isEmpty);
      expect(
        calls.keys,
        containsAll([
          'admin_import_bank_statement',
          'admin_bank_reconciliation_report',
          'admin_bank_reconciliation_candidates',
          'admin_propose_bank_match',
          'admin_review_bank_match',
          'admin_mark_bank_discrepancy',
          'admin_bank_reconciliation_audit',
        ]),
      );
      expect(
        calls['admin_import_bank_statement']!['p_bank_account_key'],
        'operating',
      );
      expect(
        calls['admin_bank_reconciliation_report']!['p_branch_id'],
        'branch-1',
      );
      expect(calls['admin_propose_bank_match']!['p_expected_version'], 3);
      expect(calls['admin_review_bank_match']!['p_approve'], isTrue);
    },
  );
}
