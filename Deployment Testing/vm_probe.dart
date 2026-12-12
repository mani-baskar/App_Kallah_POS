// DEV-only debugger inspection and explicit pause/job scheduling. Uses vm_service.
// No credentials or VM capability URL are emitted in the report.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:vm_service/vm_service_io.dart';

Future<void> main(List<String> args) async {
  try {
    await probe(args);
  } catch (error) {
    if (error is StateError && (error.message == 'PID mismatch' || error.message == 'DEV database/session is not active' || error.message.startsWith('Runtime '))) {
      stderr.writeln('DEV probe status: ${error.message}');
    }
    stderr.writeln('DEV probe failed (${error.runtimeType}); verify the current '
      'PID, DEV page and debugger connection. Private diagnostics omitted.');
    exitCode = 2;
  }
}

Future<void> probe(List<String> args) async {
  if (args.length < 2) throw ArgumentError('vm_probe.dart connection-file action');
  final text = File(args[0]).readAsStringSync().trim();
  final config = text.startsWith('{') ? jsonDecode(text) as Map : {'base_uri': text};
  var uri = Uri.parse(config['base_uri'] as String);
  if (uri.scheme == 'http') uri = uri.replace(scheme: 'ws');
  if (!uri.path.endsWith('/ws')) {
    uri = uri.replace(path: '${uri.path.endsWith('/') ? uri.path : '${uri.path}/'}ws');
  }
  final service = await vmServiceConnectUri(uri.toString())
      .timeout(const Duration(seconds: 10));
  try {
    Future<Map<String, dynamic>> rpc(String method, Map<String, dynamic> params) async {
      final value = (await service.callMethod(method, args: params)).json!;
      if (value['type'] == '@Error' || value['type'] == 'Error') {
        throw StateError('Runtime $method failed: ${value['kind']} (private detail omitted)');
      }
      return value;
    }
    final vm = await service.getVM();
    if (config['pid'] != null && config['pid'] != vm.pid) throw StateError('PID mismatch');
    final iso = vm.isolates!.singleWhere((x) => x.name == 'main').id!;
    final isolate = await service.getIsolate(iso);
    Future<Map<String, dynamic>> object(String id) => rpc('getObject', {'isolateId': iso, 'objectId': id});
    Future<Map<String, dynamic>> library(String suffix) async {
      final matches = isolate.libraries!.where((x) => suffix == 'app.dart'
        ? x.uri == 'package:app_kallah_pos/app.dart' || x.uri!.endsWith('/lib/app.dart')
        : x.uri!.endsWith(suffix)).toList();
      if (matches.length != 1) throw StateError('Expected one application library: $suffix');
      return object(matches.single.id!);
    }
    Future<Map<String, dynamic>> clazz(String suffix, String name) async {
      final lib = await library(suffix);
      final ref = (lib['classes'] as List).cast<Map>().firstWhere((x) => x['name'] == name,
        orElse: () => throw StateError('Runtime class unavailable: $name')); 
      return object(ref['id'] as String);
    }
    Future<Map<String, dynamic>> staticValue(Map cl, String name) async {
      final f = (cl['fields'] as List).cast<Map>().firstWhere((x) => x['name'] == name);
      return (await object(f['id'] as String))['staticValue'] as Map<String, dynamic>;
    }
    Map<String, dynamic>? field(Map obj, String name) {
      for (final f in (obj['fields'] as List? ?? []).cast<Map>()) {
        if ((f['decl'] as Map)['name'] == name) return Map<String, dynamic>.from(f['value'] as Map);
      }
      return null;
    }
    final environmentClass = await clazz('core/config/app_environment.dart', 'AppEnvironment');
    final environment = await object((await staticValue(environmentClass, 'buildEnvironment'))['id'] as String);
    final channel = field(environment, 'headerValue')?['valueAsString'];
    if (channel != 'dev') throw StateError('Only DEV runtime inspection is authorized');
    final providerClass = await clazz('app_data_provider.dart', 'AppDataProvider');
    final provider = await object((await staticValue(providerClass, 'shared'))['id'] as String);
    final databaseRef = field(provider, '_database')!;
    if (databaseRef['kind'] == 'Null') throw StateError('DEV database/session is not active');
    final database = await object(databaseRef['id'] as String);
    final scope = <String, String?>{
      for (final name in ['tenantUid','branchUid','deviceId','userId']) name: field(database, name)?['valueAsString'] as String?
    };
    final report = <String, dynamic>{
      'environment': channel, 'pid': vm.pid, 'vm_version': vm.version,
      'scope_sha256': sha256.convert(utf8.encode('${scope['tenantUid']}/${scope['branchUid']}')).toString(),
      'scope_complete': scope.values.every((x) => x != null && x.isNotEmpty),
      'device_identity_sha256': sha256.convert(utf8.encode('${scope['deviceId']}')).toString(),
      'active_database': true,
    };
    Future<Map<String, dynamic>> awaitResult(Map<String, dynamic> ref) async {
      if ((ref['class'] as Map?)?['name'] != '_Future') return ref;
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(deadline)) {
        final obj = await object(ref['id'] as String);
        final state = field(obj, '_state')?['valueAsString'];
        final result = field(obj, '_resultOrListeners');
        final bits = int.tryParse(state ?? '') ?? 0;
        if ((bits & 8) != 0 && result != null) return result;
        if ((bits & 16) != 0) throw StateError('Runtime operation failed (details kept private)');
        if ((bits & 4) != 0 && result != null) return awaitResult(result);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      throw TimeoutException('Runtime operation did not complete');
    }
    Future<List<Map>> listRefs(Map ref) async {
      final obj = await object(ref['id'] as String);
      if (obj['elements'] is List) return (obj['elements'] as List).cast<Map>();
      final source = field(obj, '_source') ?? field(obj, '_list');
      if (source != null) return listRefs(source);
      throw StateError('Unsupported runtime list shape');
    }
    if (args[1] == 'ledger' || args[1] == 'outbox') {
      if (args[1] == 'ledger' && (args.length != 3 || !RegExp(r'^[a-f0-9]{64}$').hasMatch(args[2]))) {
        throw ArgumentError('ledger requires an exact sale UID SHA256');
      }
      final connection = field(database, '_db');
      if (connection == null || connection['kind'] == 'Null') {
        throw StateError('Active DEV database connection required');
      }
      String sqlString(String value) => "'${value.replaceAll("'", "''")}'";
      final guard = 's.branch_id IN (SELECT branch_id FROM org_branches '
          'WHERE branch_uid=${sqlString(scope['branchUid']!)} '
          'AND tenant_uid=${sqlString(scope['tenantUid']!)})';
      Future<List<Map<String, String?>>> read(String sql) async {
        // Only the constant SELECT statements below can reach the debugger.
        final literal = jsonEncode(sql).replaceAll(r'$', r'\$');
        final ref = await awaitResult(await rpc('evaluate', {
          'isolateId': iso, 'targetId': connection['id'],
          'expression': 'rawQuery($literal)', 'disableBreakpoints': true,
        }));
        final query = await object(ref['id'] as String);
        final names = (await listRefs(field(query, '_columns')!))
            .map((v) => v['valueAsString'] as String).toList();
        final rows = <Map<String, String?>>[];
        for (final row in await listRefs(field(query, '_rows')!)) {
          final values = await listRefs(row);
          rows.add({for (var i = 0; i < names.length; i++) names[i]:
            values[i]['kind'] == 'Null' ? null : values[i]['valueAsString'] as String?});
        }
        return rows;
      }
      if (args[1] == 'outbox') {
        final rows = await read("SELECT s.state,s.aggregate_kind,s.aggregate_uid,s.local_seq,s.next_attempt_ms FROM syn_replica_commands s WHERE $guard AND s.deleted_at_ms IS NULL AND s.state!='APPLIED' ORDER BY s.local_seq LIMIT 100");
        report['unresolved_commands'] = [for (final row in rows) {
          'state': row['state'], 'aggregate_kind': row['aggregate_kind'],
          'aggregate_uid_sha256': sha256.convert(utf8.encode(row['aggregate_uid']!)).toString(),
          'local_seq': row['local_seq'], 'next_attempt_ms': row['next_attempt_ms'],
        }];
        stdout.writeln(jsonEncode(report));
        return;
      }
      final candidates = await read('SELECT s.sale_uid FROM pos_sales s WHERE $guard AND s.deleted_at_ms IS NULL');
      final matches = candidates.where((r) => sha256.convert(utf8.encode(r['sale_uid']!)).toString() == args[2]).toList();
      if (matches.length != 1) throw StateError('Scoped sale missing or duplicated');
      final where = '$guard AND s.sale_uid=${sqlString(matches.single['sale_uid']!)} AND s.deleted_at_ms IS NULL';
      report['sale_uid_sha256'] = args[2];
      report['ledger'] = {
        'lines': await read('SELECT COUNT(*) AS records,SUM(l.qty_milli) AS qty_milli,SUM(l.line_total_paise) AS amount_paise FROM pos_sale_lines l JOIN pos_sales s ON s.sale_id=l.sale_id WHERE $where AND l.deleted_at_ms IS NULL'),
        'stock_policy': await read('SELECT i.item_type,COUNT(*) AS records,SUM(l.qty_milli) AS qty_milli FROM pos_sale_lines l JOIN pos_sales s ON s.sale_id=l.sale_id JOIN mst_items i ON i.item_id=l.item_id WHERE $where AND l.deleted_at_ms IS NULL GROUP BY i.item_type'),
        'stock': await read('SELECT m.reason,COUNT(*) AS records,SUM(m.qty_delta_milli) AS qty_delta_milli FROM inv_stock_movements m JOIN pos_sale_lines l ON l.sale_line_id=m.sale_line_id JOIN pos_sales s ON s.sale_id=l.sale_id WHERE $where AND m.branch_id=s.branch_id AND m.deleted_at_ms IS NULL GROUP BY m.reason'),
        'payments': await read('SELECT p.method,p.direction,p.payment_status,COUNT(*) AS records,SUM(p.amount_paise) AS amount_paise FROM fin_payments p JOIN pos_sales s ON s.sale_id=p.sale_id WHERE $where AND p.branch_id=s.branch_id AND p.deleted_at_ms IS NULL GROUP BY p.method,p.direction,p.payment_status'),
        'cash_entries': await read("SELECT c.direction,COUNT(*) AS records,SUM(c.amount_paise) AS amount_paise FROM fin_cash_entries c JOIN pos_sales s ON (c.source_uid=s.sale_uid AND c.source_kind='SALE') OR c.source_uid IN (SELECT p.payment_uid FROM fin_payments p WHERE p.branch_id=s.branch_id AND p.sale_id=s.sale_id) WHERE $where AND c.branch_id=s.branch_id AND c.deleted_at_ms IS NULL GROUP BY c.direction"),
        'cash_drawer_links': await read("SELECT COUNT(*) AS cash_payments,COUNT(p.cash_session_id) AS drawer_linked FROM fin_payments p JOIN pos_sales s ON s.sale_id=p.sale_id WHERE $where AND p.branch_id=s.branch_id AND p.method='CASH' AND p.deleted_at_ms IS NULL"),
        'credit': await read('SELECT c.side,c.state,COUNT(*) AS records,SUM(c.principal_paise) AS principal_paise FROM crd_obligations c JOIN pos_sales s ON c.source_uid=s.sale_uid WHERE $where AND c.branch_id=s.branch_id AND c.deleted_at_ms IS NULL GROUP BY c.side,c.state'),
      };
      stdout.writeln(jsonEncode(report));
      return;
    }
    if (args[1] == 'sales' || args[1] == 'graph') {
      final salesClass = await clazz('features/sales/sales_service.dart', 'SalesService');
      final found = await rpc('getInstances', {'isolateId': iso, 'objectId': salesClass['id'], 'limit': 10});
      final matching = <Map>[];
      for (final ref in found['instances'] as List? ?? []) {
        final obj = await object((ref as Map)['id'] as String);
        final db = await object(field(obj, 'database')!['id'] as String);
        if (field(db, 'deviceId')?['valueAsString'] == scope['deviceId']) {
          matching.add(ref);
        }
      }
      if (matching.isEmpty) throw StateError('Open DEV Sales overview before probing sales');
      final loaded = await awaitResult(await rpc('invoke', {'isolateId': iso,
        'targetId': matching.first['id'], 'selector': 'load', 'argumentIds': <String>[], 'disableBreakpoints': true}));
      final snapshot = await object(loaded['id'] as String);
      if (field(snapshot, 'bills') == null) {
        report['snapshot_shape'] = {'kind': snapshot['kind'], 'class': snapshot['class'], 'fields': (snapshot['fields'] as List? ?? []).map((f) => (f['decl'] as Map)['name']).toList()};
        stdout.writeln(jsonEncode(report));
        return;
      }
      final bills = await object(field(snapshot, 'bills')!['id'] as String);
      if (field(bills, '_columns') == null) {
        report['bill_shape'] = {'kind': bills['kind'], 'class': bills['class'], 'fields': (bills['fields'] as List? ?? []).map((f) => (f['decl'] as Map)['name']).toList()};
        stdout.writeln(jsonEncode(report));
        return;
      }
      final columns = await listRefs(field(bills, '_columns')!);
      final rows = await listRefs(field(bills, '_rows')!);
      final names = columns.map((r) => r['valueAsString'] as String).toList();
      if (args[1] == 'graph') {
        if (args.length != 3 || !RegExp(r'^[a-f0-9]{64}$').hasMatch(args[2])) {
          throw ArgumentError('graph requires an exact sale UID SHA256');
        }
        final matches = <List<Map>>[];
        for (final row in rows) {
          final values = await listRefs(row);
          final uid = values[names.indexOf('sale_uid')]['valueAsString'] as String;
          if (sha256.convert(utf8.encode(uid)).toString() == args[2]) matches.add(values);
        }
        report['sale_uid_sha256'] = args[2];
        report['bill_occurrences'] = matches.length;
        if (matches.length != 1) {
          report['graph_status'] = 'MISSING_OR_DUPLICATED';
          stdout.writeln(jsonEncode(report));
          return;
        }
        final values = matches.single;
        final saleId = values[names.indexOf('sale_id')]['id'];
        report['bill'] = {for (final k in ['sale_no','status','total_paise','paid_paise','pending_paise'])
          k: values[names.indexOf(k)]['valueAsString']};
        final graph = <String, dynamic>{};
        for (final selector in ['billLines','billPayments']) {
          final result = await awaitResult(await rpc('invoke', {'isolateId': iso,
            'targetId': matching.first['id'], 'selector': selector, 'argumentIds': [saleId], 'disableBreakpoints': true}));
          final query = await object(result['id'] as String);
          final cols = (await listRefs(field(query, '_columns')!)).map((x) => x['valueAsString'] as String).toList();
          final sourceRows = await listRefs(field(query, '_rows')!);
          final safeRows = <Map<String,dynamic>>[];
          final keys = selector == 'billLines'
            ? ['sale_line_uid','line_no','qty_milli','unit_price_paise','discount_paise','tax_paise','line_total_paise']
            : ['payment_uid','method','direction','amount_paise','payment_status'];
          for (final row in sourceRows) {
            final entries = await listRefs(row);
            safeRows.add({for (final key in keys) if (cols.contains(key))
              key: key.endsWith('_uid') ? sha256.convert(utf8.encode(entries[cols.indexOf(key)]['valueAsString'] as String)).toString()
                : entries[cols.indexOf(key)]['valueAsString']});
          }
          graph[selector] = safeRows;
        }
        report['graph'] = graph;
        report['graph_sha256'] = sha256.convert(utf8.encode(jsonEncode(graph))).toString();
        stdout.writeln(jsonEncode(report));
        return;
      }
      final safe = <Map<String, dynamic>>[];
      for (final row in rows.take(3)) {
        final values = await listRefs(row);
        final record = <String, String?>{for (var i = 0; i < names.length; i++) names[i]:
          values[i]['kind'] == 'Null' ? null : values[i]['valueAsString'] as String?};
        safe.add({for (final k in ['sale_no','status','created_at_ms','total_paise','paid_paise','pending_paise']) k: record[k],
          'sale_uid_sha256': sha256.convert(utf8.encode(record['sale_uid']!)).toString()});
      }
      report['bill_count_bounded_500'] = rows.length;
      report['latest_bills'] = safe;
      stdout.writeln(jsonEncode(report));
      return;
    }
    if (args[1] == 'schedule-background') {
      final workerClass = await clazz('controlling/controlling_engine.dart', 'ControllingEngine');
      final workers = await rpc('getInstances', {'isolateId': iso, 'objectId': workerClass['id'], 'limit': 10});
      final matching = <Map<String, dynamic>>[];
      for (final ref in workers['instances'] as List? ?? []) {
        final worker = await object((ref as Map)['id'] as String);
        final infra = await object(field(worker, 'infrastructure')!['id'] as String);
        final db = await object(field(infra, 'database')!['id'] as String);
        if (field(db, 'deviceId')?['valueAsString'] == scope['deviceId'] &&
            field(worker, '_disposed')?['valueAsString'] != 'true') matching.add(worker);
      }
      if (matching.length != 1) {
        stdout.writeln(jsonEncode({'environment': channel, 'background_controller_count': matching.length}));
        throw StateError('Expected one saved DEV sync controller');
      }
      await rpc('invoke', {'isolateId': iso, 'targetId': matching.single['id'],
        'selector': 'pause', 'argumentIds': <String>[], 'disableBreakpoints': true});
      report['background_job_schedule_requested'] = true;
      report['foreground_controller_paused'] = true;
      stdout.writeln(jsonEncode(report));
      return;
    }
    if (args[1] == 'refresh') {
      final workerClass = await clazz('controlling/controlling_engine.dart', 'ControllingEngine');
      final workers = await rpc('getInstances', {'isolateId': iso, 'objectId': workerClass['id'], 'limit': 10});
      final matching = <Map<String, dynamic>>[];
      final flags = <Map<String, dynamic>>[];
      for (final ref in workers['instances'] as List? ?? []) {
        final worker = await object((ref as Map)['id'] as String);
        final infra = await object(field(worker, 'infrastructure')!['id'] as String);
        final db = await object(field(infra, 'database')!['id'] as String);
        flags.add({'device_match': field(db, 'deviceId')?['valueAsString'] == scope['deviceId'],
          'active': field(worker, '_active')?['valueAsString'], 'disposed': field(worker, '_disposed')?['valueAsString']});
        if (field(db, 'deviceId')?['valueAsString'] == scope['deviceId'] &&
            field(worker, '_active')?['valueAsString'] == 'true' &&
            field(worker, '_disposed')?['valueAsString'] != 'true') {
          matching.add(worker);
        }
      }
      if (matching.length != 1) {
        report['controller_instances'] = workers['totalCount'];
        report['controller_flags'] = flags;
        report['active_matching_controllers'] = matching.length;
        stdout.writeln(jsonEncode(report));
        throw StateError('Expected one active DEV sync controller');
      }
      final result = await rpc('invoke', {'isolateId': iso, 'targetId': matching.single['id'],
        'selector': 'refreshAll', 'argumentIds': <String>[], 'disableBreakpoints': true});
      final futureId = result['id'] as String;
      final deadline = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(deadline)) {
        final future = await object(futureId);
        final value = field(future, '_resultOrListeners');
        if (value?['kind'] == 'Bool') {
          report['refresh_completed'] = true;
          report['refresh_success'] = value!['valueAsString'] == 'true';
          stdout.writeln(jsonEncode(report));
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      report['refresh_completed'] = false;
      stdout.writeln(jsonEncode(report));
      return;
    }
    if (args[1] == 'sync') {
      final infraClass = await clazz('sync/infrastructure/infrastructure_engine.dart', 'InfrastructureEngine');
      final found = await rpc('getInstances', {'isolateId': iso, 'objectId': infraClass['id'], 'limit': 10});
      final statuses = <Map<String, dynamic>>[];
      for (final ref in found['instances'] as List? ?? []) {
        final obj = await object((ref as Map)['id'] as String);
        final linked = field(obj, 'database');
        if (linked == null || linked['kind'] == 'Null') continue;
        final linkedDb = await object(linked['id'] as String);
        if (field(linkedDb, 'deviceId')?['valueAsString'] != scope['deviceId']) continue;
        final status = <String, dynamic>{};
        for (final key in ['serverContract', 'businessWrites', 'capabilityStatus',
          'lastHold', 'pendingCommands', 'unresolvedCommands', 'pendingLegacyRows',
          'unresolvedLegacyRows', 'deviceCommands', 'lastApiSuccessMs']) {
          final value = field(obj, key);
          status[key] = value?['kind'] == 'Null' ? null : value?['valueAsString'];
        }
        statuses.add(status);
      }
      report['infrastructure'] = statuses;
      stdout.writeln(jsonEncode(report));
      return;
    }
    final appLib = await library('app.dart');
    final stateNames = (appLib['classes'] as List).cast<Map>().map((x) => x['name']).where((x) => x.toString().endsWith('AppState')).toList();
    if (stateNames.isEmpty) {
      report['session_inspection'] = 'runtime_class_unavailable';
      stdout.writeln(jsonEncode(report));
      return;
    }
    final stateClass = await clazz('app.dart', stateNames.single as String);
    final instances = await rpc('getInstances', {'isolateId': iso, 'objectId': stateClass['id'], 'limit': 2});
    report['home_state_count'] = instances['totalCount'];
    if (args[1] == 'identity') {
      // No mutation: environment/session readiness and identity comparisons only.
      final stateRefs = instances['instances'] as List? ?? [];
      if (stateRefs.length == 1) {
        final state = await object((stateRefs.single as Map)['id'] as String);
        report['selected_module'] = field(state, '_selectedId')?['valueAsString'];
        final session = field(state, '_activationSession');
        report['session_present'] = session != null && session['kind'] != 'Null';
      }
    } else if (args[1] == 'open-sales') {
      final refs = instances['instances'] as List? ?? [];
      if (refs.length != 1) throw StateError('Expected one DEV app state');
      final state = await object((refs.single as Map)['id'] as String);
      final modules = await listRefs(field(state, '_modules')!);
      for (final ref in modules) {
        final module = await object(ref['id'] as String);
        final id = field(module, 'id');
        if (id?['valueAsString'] == 'sales') {
          final invoked = await rpc('evaluate', {'isolateId': iso, 'targetId': state['id'],
            'expression': "_navigate('sales')", 'disableBreakpoints': true});
          if (invoked['kind'] != 'Null') throw StateError('Navigation did not complete');
          report['navigation_requested'] = 'sales';
          break;
        }
      }
    } else if (args[1] == 'tree') {
      final tree = await service.callServiceExtension('ext.flutter.inspector.getRootWidgetSummaryTree', isolateId: iso,
        args: {'objectGroup': 'kallah-dev-acceptance'});
      report['widget_tree'] = tree.json;
    } else if (args[1] == 'services') {
      final sales = await clazz('features/sales/sales_service.dart', 'SalesService');
      final found = await rpc('getInstances', {'isolateId': iso, 'objectId': sales['id'], 'limit': 3});
      report['sales_service_count'] = found['totalCount'];
      report['sales_class_methods'] = (sales['functions'] as List? ?? []).cast<Map>().map((x) => x['name']).toList();
    } else {
      throw ArgumentError('Supported actions: identity, sync, refresh, schedule-background, sales, graph, ledger, outbox, open-sales, tree, services');
    }
    stdout.writeln(jsonEncode(report));
  } finally {
    await service.dispose();
  }
}
