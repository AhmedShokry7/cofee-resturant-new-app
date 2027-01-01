import 'package:admin_app/features/hr/finance/data/repositories/supabase_hr_finance_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/stub_supabase_client.dart';

void main() {
  test('sends overtime hours as the adjustment quantity', () async {
    final client = StubSupabaseFunctions();
    final repository = SupabaseHrFinanceRepository.withClient(client);

    await repository.createAdjustment(
      'staff-1',
      'overtime',
      520,
      '8.00 overtime hours',
      '2026-12-20',
      overtimeAssignmentId: 'assignment-1',
      quantity: 8,
    );

    expect(client.events, [
      'rpc:admin_hr_create_overtime_adjustment_from_assignment',
    ]);
    expect(
      client.params['admin_hr_create_overtime_adjustment_from_assignment'],
      {
        'p_assignment_id': 'assignment-1',
        'p_amount': 520.0,
        'p_reason': '8.00 overtime hours',
        'p_hours': 8.0,
        'p_consent_document_id': null,
        'p_overtime_worker_consent_event_id': null,
      },
    );
  });

  test(
    'loads annual overtime hours and active worker consent evidence',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_overtime_annual_usage': {
            'used_hours': 718,
            'annual_limit_hours': 720,
            'remaining_hours': 2,
          },
          'admin_hr_overtime_consent_documents': [
            {'id': 'ot-consent-1', 'title': 'Worker signed consent'},
          ],
        },
      );
      final repository = SupabaseHrFinanceRepository.withClient(client);

      final usage = await repository.loadOvertimeAnnualUsage('staff-1', 2027);
      final documents = await repository.loadOvertimeConsentDocuments(
        'staff-1',
        '2027-01-01',
      );

      expect(usage['remaining_hours'], 2);
      expect(documents.single['id'], 'ot-consent-1');
      expect(client.params['admin_hr_overtime_annual_usage'], {
        'p_staff_id': 'staff-1',
        'p_year': 2027,
      });
      expect(client.params['admin_hr_overtime_consent_documents'], {
        'p_staff_id': 'staff-1',
        'p_effective_date': '2027-01-01',
      });
    },
  );

  test(
    'loads only matching day assignment candidates through the scoped RPC',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_overtime_assignments': [
            {'id': 'assignment-1', 'planned_hours': 4},
          ],
        },
      );
      final repository = SupabaseHrFinanceRepository.withClient(client);

      final assignments = await repository.loadOvertimeAssignments(
        'staff-1',
        '2027-01-03',
      );

      expect(assignments.single['id'], 'assignment-1');
      expect(client.params['admin_hr_overtime_assignments'], {
        'p_staff_id': 'staff-1',
        'p_effective_on': '2027-01-03',
      });
    },
  );

  test(
    'loads active Article 91 delivery proofs for the scoped worker',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_article91_notice_documents': [
            {'id': 'notice-doc-1', 'title': 'Signed receipt'},
          ],
        },
      );
      final repository = SupabaseHrFinanceRepository.withClient(client);

      final documents = await repository.loadArticle91NoticeDocuments(
        'staff-1',
      );

      expect(client.events, ['rpc:admin_hr_article91_notice_documents']);
      expect(client.params['admin_hr_article91_notice_documents'], {
        'p_staff_id': 'staff-1',
      });
      expect(documents.single['id'], 'notice-doc-1');
    },
  );

  test(
    'records notice evidence with actual date, method and document id',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_record_article91_notice': {
            'notice_delivery_recorded': true,
          },
        },
      );
      final repository = SupabaseHrFinanceRepository.withClient(client);

      await repository.recordArticle91NoticeEvidence(
        discrepancyId: 'discrepancy-1',
        notifiedAt: '2026-12-20',
        deliveryMethod: '  In-person signed receipt  ',
        deliveryDocumentId: 'notice-doc-1',
      );

      expect(client.events, ['rpc:admin_hr_record_article91_notice']);
      expect(client.params['admin_hr_record_article91_notice'], {
        'p_discrepancy_id': 'discrepancy-1',
        'p_notified_at': '2026-12-20',
        'p_delivery_method': 'In-person signed receipt',
        'p_delivery_document_id': 'notice-doc-1',
      });
    },
  );
}
