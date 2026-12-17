import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/source/domain/plugin.dart';

void main() {
  final filters = SearchFilters.fromJson({
    'url': 'https://x.test/tim-kiem?qs=1&tf=0',
    'query': 'q',
    'groups': [
      {
        'key': 'status',
        'title': 'Tình trạng',
        'options': [
          ['Hoàn thành', 's1'],
          ['Còn tiếp', 's2'],
        ],
      },
      {
        'key': 'tag',
        'title': 'Tag',
        'exclude': 'ntag',
        'sections': [
          {
            'title': 'A',
            'options': [
              ['Một', 't1'],
              ['Hai', 't2'],
            ],
          },
          {
            'title': 'B',
            'options': [
              ['Ba', 't3'],
            ],
          },
        ],
      },
      {
        'key': 'tc',
        'title': 'Độ dài',
        'single': true,
        'options': [
          ['Bất kỳ', ''],
          ['1 - 20', '1'],
          ['21 - 50', '2'],
        ],
      },
      {'key': 'empty', 'options': <Object>[]},
    ],
  });

  test('đọc nhóm, mục con và bỏ lựa chọn rỗng', () {
    expect(filters.groups.map((g) => g.key), ['status', 'tag', 'tc']);
    expect(filters.groups[1].excludeKey, 'ntag');
    expect(filters.groups[1].sections.map((s) => s.title), ['A', 'B']);
    expect(filters.groups[1].options.length, 3);
    expect(filters.groups[2].single, isTrue);
    expect(filters.groups[2].options.map((o) => o.value), ['1', '2']);
  });

  test('không chọn gì: chỉ giữ tham số cố định và từ khoá rỗng', () {
    expect(filters.buildUrl(), 'https://x.test/tim-kiem?qs=1&tf=0&q=');
  });

  test('giá trị lặp thành nhiều tham số, loại trừ dùng khoá riêng', () {
    final url = filters.buildUrl(
      query: ' tiên hiệp ',
      include: {
        'status': {'s2', 's1'},
        'tag': {'t1'},
        'tc': {'2', '1'},
      },
      exclude: {
        'tag': {'t3', 't1', 'lạ'},
      },
    );
    final uri = Uri.parse(url);
    expect(uri.queryParametersAll['status'], ['s2', 's1']);
    expect(uri.queryParametersAll['tag'], ['t1']);
    // t1 vừa chọn vừa loại: ưu tiên chọn; giá trị không có trong plugin bị bỏ.
    expect(uri.queryParametersAll['ntag'], ['t3']);
    expect(uri.queryParametersAll['tc'], ['2']);
    expect(uri.queryParameters['q'], 'tiên hiệp');
    expect(uri.queryParameters['qs'], '1');
    expect(url, contains('q=ti%C3%AAn+hi%E1%BB%87p'));
  });

  test('thiếu nhóm hợp lệ thì báo lỗi', () {
    expect(() => SearchFilters.fromJson({'url': 'https://x.test/', 'groups': <Object>[]}), throwsFormatException);
  });

  test('plugin WikiCV đi kèm app có bộ lọc', () {
    final j = jsonDecode(File('plugins/wikicv/plugin.json').readAsStringSync()) as Map<String, dynamic>;
    final f = PluginManifest.fromJson(j).searchFilters!;
    expect(f.groups.map((g) => g.key), ['status', 'official', 'gender', 'age', 'ending', 'genre', 'tag', 'tc']);
    final url = f.buildUrl(
      include: {
        'status': {'5921225a12fb5546f4b9e100'},
        'official': {'5794f03dd7ced228f4419194'},
        'genre': {'58458dc2d7ced23af03679c5'},
      },
    );
    expect(
      url,
      'https://wikicv.org/tim-kiem?qs=1&tf=0&status=5921225a12fb5546f4b9e100'
      '&official=5794f03dd7ced228f4419194&genre=58458dc2d7ced23af03679c5&q=',
    );
  });
}
