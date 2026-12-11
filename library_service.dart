import 'dart:io';

class LibraryService {
  static const exts = {'.mp3', '.m4a', '.aac', '.wav', '.flac', '.ogg', '.opus'};
  static const skipDirs = {
    'Ringtones', 'Notifications', 'Alarms', 'thumbnails', '.thumbnails',
    'DCIM', 'Pictures',
  };
  static const priority = [
    'Music', 'Download', 'Downloads', 'Documents', 'Audio', 'Telegram',
    'WhatsApp', 'Musica', 'Música', 'Bluetooth',
  ];

  static List<String> priorityRoots() =>
      [for (final n in priority) '/storage/emulated/0/$n'];

  static Future<List<String>> allRoots() async {
    final roots = <String>['/storage/emulated/0'];
    try {
      final d = Directory('/storage');
      if (await d.exists()) {
        await for (final e in d.list(followLinks: false)) {
          final name = e.path.split('/').last;
          if (e is Directory &&
              name != 'emulated' &&
              name != 'self' &&
              !name.startsWith('.')) {
            roots.add(e.path);
          }
        }
      }
    } catch (_) {}
    return roots;
  }

  /// Busca música en el almacenamiento. Llama a [onFile] por cada archivo nuevo.
  static Future<void> scan({
    required void Function(String path) onFile,
    bool Function()? cancelled,
  }) async {
    final seen = <String>{};
    final roots = [...priorityRoots(), ...await allRoots()];
    for (final r in roots) {
      if (cancelled?.call() ?? false) return;
      await _walk(Directory(r), 0, seen, onFile, cancelled);
    }
  }

  static Future<void> _walk(
    Directory dir,
    int depth,
    Set<String> seen,
    void Function(String) onFile,
    bool Function()? cancelled,
  ) async {
    if (depth > 9) return;
    if (!seen.add(dir.path)) return;
    final name = dir.path.split('/').last;
    if (skipDirs.contains(name)) return;
    if (dir.path.endsWith('/Android/data') || dir.path.endsWith('/Android/obb')) {
      return;
    }
    List<FileSystemEntity> items;
    try {
      items = await dir.list(followLinks: false).toList();
    } catch (_) {
      return;
    }
    final subs = <Directory>[];
    for (final e in items) {
      if (cancelled?.call() ?? false) return;
      final n = e.path.split('/').last;
      if (e is Directory) {
        if (!n.startsWith('.')) subs.add(e);
      } else if (e is File) {
        final i = n.lastIndexOf('.');
        if (i > 0 && exts.contains(n.substring(i).toLowerCase())) {
          if (seen.add(e.path)) onFile(e.path);
        }
      }
    }
    for (final s in subs) {
      await _walk(s, depth + 1, seen, onFile, cancelled);
    }
  }
}
