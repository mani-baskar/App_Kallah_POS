import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_kallah_pos/core/common/barcode/barcode_engine.dart';
import 'package:app_kallah_pos/core/common/image_process/image_process_engine.dart';
import 'package:app_kallah_pos/core/common/module_foundation/module_foundation.dart';
import 'package:app_kallah_pos/core/common/print/print_engine.dart';
import 'package:app_kallah_pos/core/common/scan/scan_engine.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Code formats validate checksums and generate printable labels',
    () async {
      BarcodeEngine.validate('000123', CodeFormat.code128);
      BarcodeEngine.validate('4006381333931', CodeFormat.ean13);
      expect(
        () => BarcodeEngine.validate('4006381333932', CodeFormat.ean13),
        throwsFormatException,
      );
      expect(
        () => BarcodeEngine.validate('abc\n123', CodeFormat.qr),
        throwsFormatException,
      );
      final pdf = await BarcodeEngine.labelPdf(
        value: '000123',
        title: 'Tea',
        copies: 2,
      );
      PrintEngine.validatePdf(pdf);
      final multilingual = await PrintEngine.tablePdf(
        title: 'விற்பனை',
        headers: ['Item', 'Amount'],
        rows: [
          ['தேநீர்', 'INR 10.00'],
        ],
      );
      PrintEngine.validatePdf(multilingual);
      expect(ScanEngine.normalize('000123\r\n'), '000123');
      expect(() => ScanEngine.normalize('abc\u0000def'), throwsFormatException);
      expect(
        ModuleFoundation.parsePaise('90071992547409.91'),
        9007199254740991,
      );
      expect(() => ModuleFoundation.parsePaise('1.005'), throwsFormatException);
      expect(ModuleFoundation.parseMilli('0.001'), 1);
    },
  );

  test(
    'Invalid replacement preserves image and distinct UIDs have distinct media',
    () async {
      final root = await Directory.systemTemp.createTemp('kallah_image_check_');
      addTearDown(() => root.delete(recursive: true));
      final engine = ImageProcessEngine(documentsDirectory: () async => root);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawColor(const ui.Color(0xffee3322), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(2, 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = data!.buffer.asUint8List();
      image.dispose();
      picture.dispose();
      final first = await engine.processBytes(
        entityKind: 'product',
        entityUid: 'a:b',
        bytes: bytes,
        extension: 'png',
      );
      final other = await engine.processBytes(
        entityKind: 'product',
        entityUid: 'a_b',
        bytes: bytes,
        extension: 'png',
      );
      expect(first.originalPath, isNot(other.originalPath));
      await expectLater(
        engine.processBytes(
          entityKind: 'product',
          entityUid: 'a:b',
          bytes: base64Decode('AQID'),
          extension: 'png',
        ),
        throwsA(anything),
      );
      final resolved = await engine.resolveExisting(
        entityKind: 'product',
        entityUid: 'a:b',
        forceRefresh: true,
      );
      expect(resolved?.originalPath, first.originalPath);
      expect(await File(first.originalPath).readAsBytes(), bytes);
      await engine.processBytes(
        entityKind: 'product',
        entityUid: 'a:b',
        bytes: bytes,
        extension: 'png',
      );
      expect(await File(first.originalPath).exists(), isFalse);
    },
  );

  test(
    'Shared writes use real schema and parent denial overrides explicit grants',
    () async {
      sqfliteFfiInit();
      final db = AppDatabase(
        databaseFactory: databaseFactoryFfiNoIsolate,
        databasePath: inMemoryDatabasePath,
        databaseKey: base64UrlEncode(List.generate(32, (i) => i + 1)),
        tenantUid: 'T',
        branchUid: 'B',
        deviceId: 41,
        userId: 1,
      );
      addTearDown(db.close);
      await db.upsertHostedBranch(
        hostedTenantUid: 'T',
        hostedBranchUid: 'B',
        hostedBranchCode: 'B',
        hostedBranchName: 'Branch',
        hostedBusinessType: 'retail',
      );
      await db.applySystemRoster(
        devices: [
          {
            'device_id': 41,
            'label': 'Terminal',
            'platform': 'windows',
            'status': 'active',
            'assigned_user_id': 1,
          },
        ],
        users: [
          {
            'user_id': 1,
            'display_name': 'Owner',
            'role_code': 'owner',
            'status': 'active',
          },
        ],
      );
      await db.applySystemCatalog(
        modules: [
          {'module_key': 'sales', 'enabled': true},
        ],
        features: [
          {
            'module_key': 'sales',
            'feature_key': 'sales.billing.post_bill',
            'enabled': true,
          },
        ],
        assetModules: [],
      );
      final foundation = ModuleFoundation(db, moduleCode: 'sales');
      final policy = await foundation.loadPolicy();
      expect(policy.branchName, 'Branch');
      expect(policy.can('sales.billing.post_bill'), isTrue);
      expect(policy.can('sales.history.share_whatsapp_pdf'), isFalse);
      expect(
        policy.resolveLeaseFunction(
          'sales.billing.post_bill',
          'sales_document',
        ),
        isNull,
      );
      Future<void> save() => foundation.commitEnvelope<void>(
        canonicalKey: 'sales.billing.post_bill',
        domain: 'sales_document',
        aggregateUid: 'party',
        auditAction: 'TEST_WRITE',
        commandBody: {'value': 1},
        writeLocal: (txn, policy) async {
          await txn.insert('mst_parties', {
            'party_uid': 'party',
            'tenant_uid': 'T',
            'branch_id': policy.branchId,
            'party_type': 'CUSTOMER',
            'party_name': 'Customer',
          });
        },
      );
      await save();
      final opened = await db.open();
      final outbox = (await opened.query('syn_replica_commands')).single;
      expect(outbox['local_seq'], 1);
      expect(outbox['function_key'], 'sales.billing.post_bill');
      expect(outbox['state'], 'HELD');
      expect(outbox['request_hash'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(await db.pendingPush(), isEmpty);
      await expectLater(save(), throwsA(anything));
      expect(await opened.query('syn_replica_commands'), hasLength(1));
      expect(await opened.query('sys_audit_events'), hasLength(1));
      final branch = (await opened.query('org_branches')).single['branch_id'];
      final module = (await opened.query('app_modules')).single['module_id'];
      await opened.insert('app_features', {
        'feature_uid': 'parent-denied',
        'module_id': module,
        'branch_id': branch,
        'feature_key': 'sales.billing',
        'enabled': 0,
      });
      expect(
        (await foundation.loadPolicy()).can('sales.billing.post_bill'),
        isFalse,
      );
      await opened.update(
        'org_users',
        {'status': 'DISABLED'},
        where: 'user_id=?',
        whereArgs: [1],
      );
      expect((await foundation.loadPolicy()).accessError, isNotNull);
    },
  );
}
