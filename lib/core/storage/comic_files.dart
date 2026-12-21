import 'dart:io';
import 'dart:typed_data';

import '../../l10n/l10n.dart';
import 'app_storage.dart';

class ComicFiles {
  ComicFiles(this.chapter, {this.download = false});
  final String chapter;
  final bool download;
  static Future<Directory> root(bool download) => AppStorage.dir(download ? 'comic_downloads' : 'comic_history');
  Future<Directory> get directory async => Directory(AppStorage.join((await root(download)).path, urlKey(chapter)));
  Future<File> file(String name) async => File(AppStorage.join((await directory).path, name));
  Future<File> image(String url) => file('${urlKey(url)}.img');

  static Future<File?> findLocal(String chapter, String url) async {
    for (final download in [false, true]) {
      final file = await ComicFiles(chapter, download: download).image(url);
      if (await file.exists()) return file;
    }
    return null;
  }

  static final _saving = <String, Future<void>>{};
  Future<void> save(String url, Future<Uint8List> Function() load) async {
    final target = await image(url);
    if (await target.exists()) return;
    return _saving[target.path] ??=
        () async {
          await target.parent.create(recursive: true);
          final bytes = await load();
          if (bytes.isEmpty) throw FormatException(tr.comicEmptyImage);
          final tmp = File('${target.path}.tmp');
          await tmp.writeAsBytes(bytes);
          await tmp.rename(target.path);
        }().whenComplete(() {
          _saving.remove(target.path);
        });
  }

  Future<void> remove() async {
    final dir = await directory;
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
