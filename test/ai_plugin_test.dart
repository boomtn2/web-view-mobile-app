import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/core/webview/webview_engine.dart';
import 'package:webview/features/source/data/ai_source_scanner.dart';
import 'package:webview/features/source/data/plugin_repository_impl.dart';
import 'package:webview/features/source/data/plugin_source.dart';
import 'package:webview/features/source/domain/ai_plugin.dart';
import 'package:webview/features/translate/data/api_translator.dart';

class _Ai extends Fake implements ApiTranslator {
  _Ai({this.novel = false});
  final bool novel;
  int calls = 0;
  @override
  Future<String> request(
    Map<String, Object?> body,
    void Function(String) onPartial, [
    bool Function()? isCancelled,
  ]) async {
    expect(body['text'], isNot(contains('PRIVATE')));
    expect(body['text'], isNot(contains('/login')));
    expect(body['text'], isNot(contains('/search')));
    return [
      '{"books":"a.book","language":"en"}',
      '{"title":"h1","chapters":"a.chapter","reverse":true}',
      novel ? '{"content":"div.story","next":"a.next"}' : '{"images":"img.page","next":"a.next"}',
    ][calls++];
  }
}

// Run the actual generated JavaScript against a small DOM fixture.
class _Web extends Fake implements WebViewEngine {
  String current = '';
  bool empty = false;
  @override
  Future<T> serial<T>(Future<T> Function() task) => task();
  @override
  Future<void> open(String url, {bool force = false}) async {
    current = url;
  }

  @override
  Future<Map<String, dynamic>> eval(String code, [Map<String, dynamic> arguments = const {}]) async {
    if (code.startsWith('return JSON.stringify')) return {'url': current};
    final result = await Process.run('node', [
      '-e',
      '''
const location=new URL(${jsonEncode(current)});
const make=(name,text,href)=>({
  localName:name,classList:[],id:'',href,textContent:text,innerText:text,
  closest(k){return k==='a[href]' && href ? this:null},
  getAttribute(k){return k==='href'?href:k==='data-src'?'/PRIVATE.jpg':null},
  querySelector(){return null}
});
const dom={
 'a[href]':[make('a','Login','https://external.example/login'),make('a','Đăng nhập','/login?token=PRIVATE&next=/novel')],
 'div.story':[make('div','PRIVATE prose from the novel long enough to read.')],
 'a.book':[make('a','PRIVATE title','https://books.example/novel')],
 'h1':[make('h1','PRIVATE novel')],
 'a.chapter':[2,1].map(i=>make('a','Chapter '+i,'https://books.example/chapter/'+i)),
 'img.page':${empty ? '[]' : "[make('img','')]"},
 'a.next':[make('a','Next','https://books.example/chapter/2')]
};
const document={body:{children:[1]},documentElement:{lang:'en'},title:'PRIVATE',
  forms:[{method:'post',action:'/auth'},{method:'get',action:'/search',
    querySelector:()=>null,querySelectorAll:()=>[{name:'keyword',type:'text',value:'PRIVATE'}]}],
  querySelectorAll:k=>k.includes(',')?Object.values(dom).flat():dom[k]||[],
  querySelector:k=>dom[k]?.[0]};
global.setTimeout=fn=>fn();
(async()=>{
$code
})().then(console.log);
''',
    ]);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    return jsonDecode(result.stdout as String) as Map<String, dynamic>;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PluginRepositoryImpl repo;
  late _Web web;
  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('ai_source');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    web = _Web();
    repo = PluginRepositoryImpl(web);
    await repo.init();
  });
  test('Scans three pages, persists scripts and refuses duplicate sources', () async {
    final stages = <int>[];
    final scanner = AiSourceScanner(web, _Ai(), repo);
    final m = await scanner.install('books.example', stages.add, () => false);
    expect(stages, [1, 2, 3]);
    expect(web.current, 'https://books.example/chapter/1');
    expect(m.language, 'en');
    final restored = PluginRepositoryImpl(web);
    await restored.init();
    expect(restored.sourceForUrl(web.current).id, m.id);
    final chapter = await restored.sourceForUrl(web.current).fetchChapter(web.current);
    expect(chapter.images, ['https://books.example/PRIVATE.jpg']);
    expect(chapter.nextUrl, 'https://books.example/chapter/2');
    final source = restored.sourceForUrl(web.current);
    expect(source.loginUrl, 'https://books.example/login');
    expect(m.searchUrl, 'https://books.example/search?keyword={query}');
    const query = 'Tình yêu & 100%';
    final installed = restored.plugins.firstWhere((p) => p.manifest.id == m.id);
    final results = await PluginSource(installed, web).search(query);
    expect(results.isEmpty, isFalse);
    expect(Uri.parse(web.current).queryParameters, {'keyword': query});
    await expectLater(scanner.install('books.example', stages.add, () => false), throwsFormatException);
    await repo.uninstall(m.id);
    expect(repo.plugins.any((p) => p.manifest.id == m.id), isFalse);
  });
  test('Prose uses the text selector and skips unrelated images', () async {
    final scanner = AiSourceScanner(web, _Ai(novel: true), repo);
    await scanner.install('books.example', (_) {}, () => false);
    final chapter = await repo.sourceForUrl(web.current).fetchChapter(web.current);
    expect(chapter.images, isEmpty);
    expect(chapter.paragraphs.single, startsWith('PRIVATE prose'));
  });
  test('Empty chapter and cancellation cannot install', () async {
    web.empty = true;
    final scanner = AiSourceScanner(web, _Ai(), repo);
    final before = repo.plugins.length;
    await expectLater(scanner.install('books.example', (_) {}, () => false), throwsFormatException);
    expect(scanner.loginUrl, 'https://books.example/login');
    await expectLater(scanner.install('books.example', (_) {}, () => true), throwsStateError);
    expect(repo.plugins, hasLength(before));
  });
  test('Rejects foreign navigation, invalid URLs and executable model output', () {
    for (final url in ['javascript:alert(1)', 'file:///tmp', 'http://127.0.0.1', 'https://user:pwd@a.example']) {
      expect(() => AiPlugin.website(url), throwsFormatException);
    }
    final plugin = AiPlugin(AiPlugin.website('books.example'));
    plugin.discover({'login': 'https://other.example/login', 'action': 'https://other.example/search', 'key': 'q'});
    expect(plugin.loginUrl, isNull);
    expect(plugin.accepts('https://books.example.evil.example'), isFalse);
    expect(() => plugin.add('chapter', '{"content":"body"}'), throwsFormatException);
    expect(() => plugin.add('bookList', '{"books":"a;alert(1)"}'), throwsFormatException);
  });
}
