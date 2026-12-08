import 'dart:convert';

import 'package:admin_app/features/visual_editor/data/visual_editor_repository.dart';
import 'package:admin_app/features/visual_editor/domain/design_contract.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class _RpcClient extends http.BaseClient {
  final calls = <String>[];
  final bodies = <String, Map<String, dynamic>>{};
  final themeJson = const DesignTheme(
    preset: DesignPreset.modern,
    spacingScale: DesignSpacingScale.spacious,
  ).toJson();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final rpc = request.url.path.split('/').last;
    calls.add(rpc);
    final body = await request.finalize().bytesToString();
    bodies[rpc] = body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(body) as Map<String, dynamic>;

    final response = switch (rpc) {
      'admin_list_app_design_theme_presets' => [
        {
          'id': 'preset-1',
          'name': 'Modern spacious',
          'schema_version': 3,
          'theme': themeJson,
          'updated_at': '2026-12-07T00:00:00Z',
        },
      ],
      'admin_save_app_design_theme_preset' => {
        'id': 'preset-2',
        'name': 'Modern draft',
        'schema_version': 3,
        'theme': themeJson,
        'updated_at': '2026-12-07T00:00:01Z',
      },
      'admin_set_modern_theme_approval' => {'approved': true},
      'admin_list_app_design_versions_page' => {
        'items': [
          {
            'id': 'version-8',
            'version_number': 8,
            'published_at': '2026-12-08T12:00:00Z',
            'schema_version': 3,
            'name': 'Page eight',
            'note': null,
          },
        ],
        'has_more': true,
        'next_before_version': 8,
      },
      'admin_restore_app_design_version' => {
        'id': 'restored-version-3',
        'version_number': 3,
        'published_at': '2026-12-08T12:00:00Z',
        'schema_version': 1,
        'name': 'Restored version 1',
        'note': 'restored from version 1',
      },
      _ => {'deleted': true},
    };
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(response))),
      200,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }
}

void main() {
  test('theme library uses theme-only centralized RPCs', () async {
    final transport = _RpcClient();
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
      httpClient: transport,
    );
    addTearDown(client.dispose);
    final repository = SupabaseVisualEditorRepository(client: client);

    final presets = await repository.listThemePresets();
    expect(presets, hasLength(1));
    expect(presets.single.theme.preset, DesignPreset.modern);
    expect(presets.single.theme.spacingScale, DesignSpacingScale.spacious);

    final saved = await repository.saveThemePreset(
      name: 'Modern draft',
      theme: presets.single.theme,
    );
    expect(saved.id, 'preset-2');
    expect(transport.bodies['admin_save_app_design_theme_preset'], {
      'p_id': null,
      'p_name': 'Modern draft',
      'p_theme': transport.themeJson,
    });

    await repository.deleteThemePreset('preset-2');
    await repository.setModernThemeApproval(
      approved: true,
      note: 'Reviewed the customer preview',
    );
    final restored = await repository.restoreVersion('source-version-1');
    expect(restored.id, 'restored-version-3');
    expect(restored.versionNumber, 3);
    expect(restored.name, 'Restored version 1');
    expect(restored.note, 'restored from version 1');
    expect(transport.bodies['admin_restore_app_design_version'], {
      'p_version_id': 'source-version-1',
    });
    final history = await repository.listVersionPage(
      limit: 20,
      beforeVersion: 9,
    );
    expect(history.items.single.versionNumber, 8);
    expect(history.hasMore, isTrue);
    expect(history.nextBeforeVersion, 8);
    expect(transport.bodies['admin_list_app_design_versions_page'], {
      'p_before_version': 9,
      'p_limit': 20,
    });
    expect(transport.bodies['admin_set_modern_theme_approval'], {
      'p_approved': true,
      'p_approval_note': 'Reviewed the customer preview',
    });
    expect(transport.calls, [
      'admin_list_app_design_theme_presets',
      'admin_save_app_design_theme_preset',
      'admin_delete_app_design_theme_preset',
      'admin_set_modern_theme_approval',
      'admin_restore_app_design_version',
      'admin_list_app_design_versions_page',
    ]);
  });
}
