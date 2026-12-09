// DEV-only debugger inspection. Uses the existing vm_service dependency.
// No credentials or VM capability URL are emitted in the report.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:vm_service/vm_service_io.dart';

Future<void> main(List<String> args) async {
  if (args.length < 2) throw ArgumentError('vm_probe.dart connection-file action');
  final text = File(args[0]).readAsStringSync().trim();
  final config = text.startsWith('{') ? jsonDecode(text) as Map : {'base_uri': text};
  var uri = Uri.parse(config['base_uri'] as String);
  if (uri.scheme == 'http') uri = uri.replace(scheme: 'ws');
  if (!uri.path.endsWith('/ws')) {
    uri = uri.replace(path: '${uri.path.endsWith('/') ? uri.path : '${uri.path}/'}ws');
  }
  final service = await vmServiceConnectUri(uri.toString());
  try {
    Future<Map<String, dynamic>> rpc(String method, Map<String, dynamic> params) async =>
        (await service.callMethod(method, args: params)).json!;
    final vm = await service.getVM();
    if (config['pid'] != null && config['pid'] != vm.pid) throw StateError('PID mismatch');
    final iso = vm.isolates!.singleWhere((x) => x.name == 'main').id!;
    final isolate = await service.getIsolate(iso);
    Future<Map<String, dynamic>> object(String id) => rpc('getObject', {'isolateId': iso, 'objectId': id});
    Future<Map<String, dynamic>> library(String suffix) async => object(
      isolate.libraries!.firstWhere((x) => x.uri!.endsWith(suffix)).id!);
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
    if (args[1] == 'sales') {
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
            field(worker, '_disposed')?['valueAsString'] != 'true') matching.add(worker);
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
        report['selected_module'] = field(state, '_selectedModuleId')?['valueAsString'];
        report['session_present'] = field(state, '_session')?['kind'] != 'Null';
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
          await rpc('invoke', {'isolateId': iso, 'targetId': state['id'],
            'selector': '_navigate', 'argumentIds': [id!['id']], 'disableBreakpoints': true});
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
      throw ArgumentError('Supported actions: identity, tree, services');
    }
    stdout.writeln(jsonEncode(report));
  } finally {
    await service.dispose();
  }
}
