import 'package:file_picker/file_picker.dart';

import 'vfs.dart';

class PickedFileEntry {
  final String path;
  final String name;
  const PickedFileEntry({required this.path, required this.name});
}

/// v2.8.0 (AE-02): set when the last pick dropped one or more files because
/// they exceeded the in-memory limit, so the screen can show a real message
/// instead of looking unresponsive. A cancelled picker leaves it false.
bool lastPickRejectedOversize = false;

/// Pick one or more files and return paths the crypto engine can read.
///
/// Browser pickers never expose a durable path, so the bytes are loaded
/// and registered in the in-memory store; native pickers keep their real
/// paths.
Future<List<PickedFileEntry>?> pickFilesForApp({
  bool allowMultiple = false,
  List<String>? allowedExtensions,
}) async {
  lastPickRejectedOversize = false;
  final type = (allowedExtensions == null || isMobileApp)
      ? FileType.any
      : FileType.custom;
  final extensions =
      (allowedExtensions == null || isMobileApp) ? null : allowedExtensions;

  final List<PlatformFile> picked;
  if (allowMultiple) {
    picked = await FilePicker.pickFiles(
      type: type,
      allowedExtensions: extensions,
    );
  } else {
    final one = await FilePicker.pickFile(
      type: type,
      allowedExtensions: extensions,
    );
    picked = one == null ? const <PlatformFile>[] : [one];
  }
  if (picked.isEmpty) return null;

  final out = <PickedFileEntry>[];
  for (final file in picked) {
    if (isWebPlatform) {
      // The browser only hands out bytes, so register them in the virtual
      // file system.
      final bytes = await file.readAsBytes();
      // v2.7.10 (audit AD-04): the store enforces the per-file / total size
      // caps and returns null when the file is too large to keep.
      final stored = storePickedFileBytes(file.name, bytes);
      if (stored == null) {
        lastPickRejectedOversize = true;
        continue;
      }
      out.add(PickedFileEntry(path: stored, name: file.name));
      continue;
    }
    final path = file.path;
    if (path == null) continue;
    out.add(PickedFileEntry(path: path, name: file.name));
  }
  return out.isEmpty ? null : out;
}
