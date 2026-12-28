import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

// Static discovery is deliberately inclusive. Call sites and surface classes
// are candidates, not proof of reachability or runtime performance coverage.
void main(List<String> args) {
  final output = Directory(args.isEmpty ? 'docs/performance' : args.single)
    ..createSync(recursive: true);
  final surfaces = <Map<String, Object?>>[];
  final requests = <Map<String, Object?>>[];
  final parseErrors = <String>[];
  for (final root in ['lib', 'app/admin_app/lib']) {
    final files =
        Directory(root)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final parsed = parseString(content: file.readAsStringSync());
      if (parsed.errors.isNotEmpty) parseErrors.add(file.path);
      parsed.unit.accept(
        _Inventory(
          app: root == 'lib' ? 'customer' : 'admin',
          path: file.path.replaceAll('\\', '/'),
          line: (offset) => parsed.lineInfo.getLocation(offset).lineNumber,
          surfaces: surfaces,
          requests: requests,
        ),
      );
    }
  }
  final assetFiles = <Map<String, Object>>[];
  for (final root in ['assets', 'app/admin_app/assets']) {
    if (!Directory(root).existsSync()) continue;
    for (final file in Directory(
      root,
    ).listSync(recursive: true).whereType<File>()) {
      assetFiles.add({
        'path': file.path.replaceAll('\\', '/'),
        'bytes': file.lengthSync(),
      });
    }
  }
  assetFiles.sort((a, b) => (b['bytes'] as int).compareTo(a['bytes'] as int));
  final encoder = const JsonEncoder.withIndent('  ');
  File('${output.path}/inventory.json').writeAsStringSync(
    '${encoder.convert({'method': 'Dart AST: routeName fields, AdminDestination registrations, surface classes, dialog/sheet calls, tab constructors', 'limitations': 'Inclusive candidates can overlap; custom/dynamic wrappers need manual reachability review. Static discovery is not runtime coverage.', 'parseErrors': parseErrors, 'surfaces': surfaces, 'networkCallSites': requests, 'assets': assetFiles})}\n',
  );
  const columns = [
    'app',
    'kind',
    'name',
    'file',
    'line',
    'status',
    'initialRenderMs',
    'meaningfulContentMs',
    'interactiveMs',
    'dataLoadMs',
    'networkRequests',
    'duplicateRequests',
    'rebuilds',
    'memoryBytes',
    'uiP50Ms',
    'uiP95Ms',
    'uiP99Ms',
    'rasterP95Ms',
    'beforeAfter',
    'nextStep',
  ];
  String cell(Object? value) =>
      '"${(value ?? '').toString().replaceAll('"', '""')}"';
  File('${output.path}/screen_matrix.csv').writeAsStringSync(
    [
      columns.join(','),
      for (final row in surfaces)
        columns.map((key) => cell(row[key])).join(','),
    ].join('\n'),
  );
  stdout.writeln(
    encoder.convert({
      'surfacesByApp': {
        for (final app in ['customer', 'admin'])
          app: surfaces.where((s) => s['app'] == app).length,
      },
      'byKind': {
        for (final kind in surfaces.map((s) => s['kind']).toSet())
          '$kind': surfaces.where((s) => s['kind'] == kind).length,
      },
      'networkCallSites': requests.length,
      'assets': assetFiles.length,
      'parseErrors': parseErrors,
    }),
  );
  if (parseErrors.isNotEmpty) exitCode = 1;
}

class _Inventory extends RecursiveAstVisitor<void> {
  _Inventory({
    required this.app,
    required this.path,
    required this.line,
    required this.surfaces,
    required this.requests,
  });
  final String app;
  final String path;
  final int Function(int) line;
  final List<Map<String, Object?>> surfaces;
  final List<Map<String, Object?>> requests;

  void surface(AstNode node, String kind, String name) => surfaces.add({
    'app': app,
    'kind': kind,
    'name': name,
    'file': path,
    'line': line(node.offset),
    'status': 'not_runtime_measured',
    'nextStep': 'Resolve reachable scenario and isolated fixtures; capture profile/release trace on target hardware.',
  });

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final name = node.namePart.typeName.lexeme;
    if (RegExp(r'(Page|Screen|View|Dialog|Sheet)$').hasMatch(name)) {
      surface(node, 'surface_class', name);
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.name.lexeme == 'routeName') {
      surface(node, 'route', node.initializer?.toSource() ?? 'dynamic');
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type.toSource();
    if (type == 'AdminDestination') {
      final ids = node.argumentList.arguments.whereType<NamedArgument>().where(
        (a) => a.name.lexeme == 'id',
      );
      surface(
        node,
        'admin_destination',
        ids.isEmpty ? 'dynamic' : ids.first.argumentExpression.toSource(),
      );
    } else if ([
      'Tab',
      'TabBar',
      'TabBarView',
      'CupertinoTabView',
    ].contains(type)) {
      surface(node, 'tab_callsite', type);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    // Non-const constructor syntax is a MethodInvocation in this analyzer.
    if (name == 'AdminDestination' && node.target == null) {
      final ids = node.argumentList.arguments.whereType<NamedArgument>().where(
        (a) => a.name.lexeme == 'id',
      );
      surface(
        node,
        'admin_destination',
        ids.isEmpty ? 'dynamic' : ids.first.argumentExpression.toSource(),
      );
    } else if ([
      'Tab',
      'TabBar',
      'TabBarView',
      'CupertinoTabView',
    ].contains(name)) {
      surface(node, 'tab_callsite', name);
    }
    if (RegExp(r'^(show|open).*?(Dialog|Sheet)$').hasMatch(name)) {
      surface(node, 'overlay_callsite', name);
    }
    if ([
      'rpc',
      'from',
      'invoke',
      'channel',
      'select',
      'createSignedUrl',
      'createSignedUrlsResult',
      'download',
      'uploadBinary',
      'get',
      'post',
    ].contains(name)) {
      final first = node.argumentList.arguments.firstOrNull?.argumentExpression;
      final value = first is SimpleStringLiteral ? first.value : null;
      requests.add({
        'app': app,
        'file': path,
        'line': line(node.offset),
        'operation': name,
        'literalTarget':
            value != null &&
                RegExp(r'^[a-zA-Z_][a-zA-Z_0-9.]*$').hasMatch(value)
            ? value
            : null,
        'status': 'static_candidate_not_observed_request',
      });
    }
    super.visitMethodInvocation(node);
  }
}
