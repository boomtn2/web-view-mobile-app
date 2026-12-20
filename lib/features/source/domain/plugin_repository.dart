import 'ai_plugin.dart';
import 'novel_source.dart';
import 'plugin.dart';

/// Plugin đã cài, các kho plugin và các nguồn truyện tạo từ plugin.
abstract class PluginRepository {
  /// Kho đi kèm app (assets).
  static const String builtinRepo = 'asset:///plugins/index.json';

  Future<void> init();

  /// Phát ra mỗi khi danh sách plugin hoặc kho thay đổi.
  Stream<void> get changes;

  List<LoadedPlugin> get plugins;
  List<NovelSource> get sources;

  /// Kho người dùng thêm (không gồm [builtinRepo]).
  List<String> get repos;

  /// Nguồn nhận [url]; không có thì trả về [MissingSource].
  NovelSource sourceForUrl(String url);

  Future<RepoIndex> fetchRepo(String url);
  Future<void> addRepo(String url);
  Future<void> removeRepo(String url);

  /// Tải plugin.json ở [pluginJsonUrl] cùng các script rồi cài (ghi đè bản cũ).
  Future<PluginManifest> install(String pluginJsonUrl);
  Future<PluginManifest> installGenerated(AiPlugin plugin, String chapterUrl);
  Future<void> uninstall(String id);
}
