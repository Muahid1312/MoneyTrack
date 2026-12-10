import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneytrack/core/utils/staged_export.dart';

void main() {
  late Directory directory;
  late File destination;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('moneytrack-export-test');
    destination = File('${directory.path}/report.csv');
  });

  tearDown(() => directory.delete(recursive: true));

  test('only publishes the finished export', () async {
    final result = await writeStagedExport(
      destination,
      byteCount: 3,
      write: (staging) async {
        await staging.writeAsBytes([1, 2, 3], flush: true);
        expect(await destination.exists(), isFalse);
      },
    );

    expect(result.path, destination.path);
    expect(await result.readAsBytes(), [1, 2, 3]);
    expect(await directory.list().length, 1);
  });

  test('removes a partial file and preserves the disk error', () async {
    const failure = FileSystemException('Synthetic disk-full failure');
    await expectLater(
      writeStagedExport(
        destination,
        byteCount: 3,
        write: (staging) async {
          await staging.writeAsBytes([1], flush: true);
          throw failure;
        },
      ),
      throwsA(same(failure)),
    );

    expect(await directory.list().isEmpty, isTrue);
  });

  test('short write does not replace an existing export', () async {
    await destination.writeAsBytes([4, 5, 6]);

    await expectLater(
      writeStagedExport(
        destination,
        byteCount: 3,
        write: (staging) async {
          await staging.writeAsBytes([1], flush: true);
        },
      ),
      throwsFormatException,
    );

    expect(await destination.readAsBytes(), [4, 5, 6]);
    expect(await directory.list().length, 1);
  });
}
