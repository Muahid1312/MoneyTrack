import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneytrack/data/database/app_database.dart';
import 'package:moneytrack/features/backup/application/backup_codec.dart';
import 'package:moneytrack/features/backup/presentation/backup_screen.dart';
import 'package:moneytrack/features/documents/application/document_service.dart';

Uint8List _recognizedHeader() {
  // Only the picker-level format inspection is exercised; this is not an
  // authenticated backup and should never be passed to the restore flow.
  final header = utf8.encode(
    jsonEncode({
      'format': 'moneytrack-backup',
      'version': 1,
      'schema': AppDatabase.schemaVersion,
      'cipher': 'AES-256-GCM',
      'kdf': 'argon2id',
      'memory': 65536,
      'iterations': 3,
      'parallelism': 1,
    }),
  );
  final length = ByteData(4)..setUint32(0, header.length, Endian.big);
  return Uint8List.fromList([
    ...ascii.encode(BackupCodec.magic),
    ...length.buffer.asUint8List(),
    ...header,
    ...List.filled(17, 0),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(
    () => messenger.setMockMethodCallHandler(DocumentBridge.channel, null),
  );

  for (final unreadable in [false, true]) {
    testWidgets(
      unreadable
          ? 'an unreadable replacement clears the previous backup selection'
          : 'an invalid replacement clears the previous backup selection',
      (tester) async {
        var picks = 0;
        messenger.setMockMethodCallHandler(DocumentBridge.channel, (
          call,
        ) async {
          expect(call.method, 'pick');
          switch (picks++) {
            case 0:
              return {
                'name': 'previous.mtbackup',
                'bytes': _recognizedHeader(),
              };
            case 1:
              return null; // A cancelled picker is not a failed selection.
            default:
              if (unreadable) throw PlatformException(code: 'IMPORT');
              return {'name': 'invalid.mtbackup', 'bytes': Uint8List(3)};
          }
        });

        // Keep both the picker and restore action in the ListView viewport.
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 1200);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: BackupScreen())),
        );

        final pick = find.text('Choose encrypted backup');
        final restore = find.text('Authenticate, validate and review restore');
        Future<void> choose() async {
          await tester.ensureVisible(pick);
          await tester.tap(pick);
          await tester.pumpAndSettle();
        }

        await choose();
        expect(find.text('previous.mtbackup'), findsOneWidget);
        expect(restore, findsOneWidget);

        await choose();
        expect(find.text('previous.mtbackup'), findsOneWidget);
        expect(restore, findsOneWidget);

        await choose();
        expect(find.text('previous.mtbackup'), findsNothing);
        expect(restore, findsNothing);
        expect(
          find.text(
            'Unsupported, unreadable or oversized backup. Live data is unchanged.',
          ),
          findsOneWidget,
        );
      },
    );
  }
}
