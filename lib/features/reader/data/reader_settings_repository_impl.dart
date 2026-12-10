import 'dart:io';

import '../../../core/storage/app_storage.dart';
import '../domain/reader_settings.dart';

/// Lưu ở `<thư mục app>/reader_settings.json`.
class ReaderSettingsRepositoryImpl implements ReaderSettingsRepository {
  Future<File> _file() async => File(AppStorage.join((await AppStorage.root()).path, 'reader_settings.json'));

  @override
  Future<ReaderSettings> load() async {
    final j = await AppStorage.readJson(await _file());
    return j is Map ? ReaderSettings.fromJson(Map<String, dynamic>.from(j)) : const ReaderSettings();
  }

  @override
  Future<void> save(ReaderSettings settings) async => AppStorage.writeJson(await _file(), settings.toJson());
}
