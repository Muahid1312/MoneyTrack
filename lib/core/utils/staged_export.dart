import 'dart:io';

/// Publishes an export only after the copy is complete. The staging file is
/// beside the destination so the final rename stays on the same filesystem.
Future<File> writeStagedExport(
  File destination, {
  required int byteCount,
  required Future<void> Function(File staging) write,
}) async {
  final staging = File('${destination.path}.part');
  try {
    await write(staging);
    if (await staging.length() != byteCount) {
      throw const FormatException('Incomplete file write');
    }
    return await staging.rename(destination.path);
  } catch (_) {
    try {
      if (await staging.exists()) await staging.delete();
    } on FileSystemException {
      // Preserve the original failure. The stale-file cleanup can try again.
    }
    rethrow;
  }
}
