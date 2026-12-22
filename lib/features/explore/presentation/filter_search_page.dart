import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/ads/ad_banner.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/novel_source.dart';
import '../../source/domain/plugin.dart';

/// Trạng thái một lựa chọn trong bộ lọc: chưa chọn, chọn, hoặc loại trừ.
enum _Pick { none, include, exclude }

/// Tìm truyện theo bộ lọc khai báo trong plugin (`searchFilters`): người dùng
/// chọn thể loại, tag…; app dựng URL tìm kiếm rồi mở danh sách kết quả.
/// Lựa chọn được giữ khi quay lại từ trang kết quả.
class FilterSearchPage extends StatefulWidget {
  const FilterSearchPage({super.key, required this.source});

  final NovelSource source;

  @override
  State<FilterSearchPage> createState() => _FilterSearchPageState();
}

class _FilterSearchPageState extends State<FilterSearchPage> {
  final _query = TextEditingController();
  final _tagQuery = TextEditingController();

  /// Khoá nhóm → giá trị → trạng thái (chỉ lưu include/exclude).
  final Map<String, Map<String, _Pick>> _picks = {};

  SearchFilters get _filters => widget.source.searchFilters!;

  @override
  void initState() {
    super.initState();
    _tagQuery.addListener(_refresh);
    _query.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _query.dispose();
    _tagQuery.dispose();
    super.dispose();
  }

  _Pick _pick(FilterGroup g, String value) => _picks[g.key]?[value] ?? _Pick.none;

  void _set(FilterGroup g, String value, _Pick pick) => setState(() {
    final m = _picks.putIfAbsent(g.key, () => {});
    if (g.single) m.clear();
    if (pick == _Pick.none) {
      m.remove(value);
    } else {
      m[value] = pick;
    }
  });

  /// Chạm lần lượt: chọn → loại trừ (nếu nhóm cho phép) → bỏ.
  void _cycle(FilterGroup g, String value) => _set(g, value, switch (_pick(g, value)) {
    _Pick.none => _Pick.include,
    _Pick.include => g.excludeKey != null ? _Pick.exclude : _Pick.none,
    _Pick.exclude => _Pick.none,
  });

  void _clearGroup(FilterGroup g) => setState(() => _picks.remove(g.key));

  int get _count => _picks.values.fold(0, (n, m) => n + m.length);

  void _clear() => setState(() {
    _picks.clear();
    _query.clear();
  });

  Set<String> _values(String key, _Pick pick) => {
    for (final e in (_picks[key] ?? const <String, _Pick>{}).entries)
      if (e.value == pick) e.key,
  };

  /// Tiêu đề trang kết quả: từ khoá và vài lựa chọn đầu tiên.
  String _summary() {
    final labels = <String>[
      if (_query.text.trim().isNotEmpty) '“${_query.text.trim()}”',
      for (final g in _filters.groups)
        for (final o in g.options)
          if (_pick(g, o.value) == _Pick.include) o.label else if (_pick(g, o.value) == _Pick.exclude) '−${o.label}',
    ];
    if (labels.isEmpty) return context.l10n.filterResults;
    return labels.length <= 3 ? labels.join(' · ') : '${labels.take(3).join(' · ')} +${labels.length - 3}';
  }

  void _search() {
    FocusScope.of(context).unfocus();
    final f = _filters;
    final url = f.buildUrl(
      query: _query.text,
      include: {for (final g in f.groups) g.key: _values(g.key, _Pick.include)},
      exclude: {for (final g in f.groups) g.key: _values(g.key, _Pick.exclude)},
    );
    widget.source.invalidate(url);
    context.push(Routes.filterResults(widget.source.id, url, _summary()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = _filters;
    final loginUrl = widget.source.loginUrl;
    final rows = <(FilterGroup, FilterSection?)>[
      for (final g in f.groups) ...[
        (g, null),
        if (_tagQuery.text.trim().isEmpty && (g.excludeKey != null || g.sections.length > 1))
          for (final section in g.sections) (g, section),
      ],
    ];
    return Scaffold(
      appBar: PaperAppBar(
        title: Text(l10n.filterSearchOn(widget.source.name)),
        actions: [
          if (loginUrl != null)
            IconButton(
              tooltip: l10n.signIn,
              icon: const Icon(Icons.account_circle),
              onPressed: () => openBrowser(context, url: loginUrl, title: widget.source.name),
            ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: rows.length + (f.queryKey == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (f.queryKey != null && index == 0) {
            return TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: widget.source.searchHint,
                isDense: true,
              ),
            );
          }
          final (g, section) = rows[index - (f.queryKey == null ? 0 : 1)];
          return g.excludeKey != null || g.sections.length > 1
              ? _TagGroup(state: this, group: g, section: section)
              : _ChipGroup(state: this, group: g);
        },
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AdBanner(),
          _BottomBar(
            state: this,
            count: _count,
            onClear: _count > 0 || _query.text.isNotEmpty ? _clear : null,
            onSearch: _search,
          ),
        ],
      ),
    );
  }
}

/// Tiêu đề một nhóm lọc, kèm số lựa chọn đang bật.
class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title, {this.count = 0});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall?.copyWith(fontFamily: Paper.serif, color: context.paper.ink);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              style: style?.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (count > 0) ...[const SizedBox(width: 8), _CountBadge(count)],
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(color: context.paper.cinnabarDeep, borderRadius: BorderRadius.circular(10)),
    child: Text(
      '$count',
      style: TextStyle(color: context.paper.core, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

/// Một lựa chọn: son khi chọn, mực gạch ngang khi loại trừ.
class _OptionChip extends StatelessWidget {
  const _OptionChip({required this.label, required this.pick, required this.onTap});

  final String label;
  final _Pick pick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = pick != _Pick.none;
    final exclude = pick == _Pick.exclude;
    return FilterChip(
      label: Text(label),
      selected: on,
      showCheckmark: false,
      avatar: on ? Icon(exclude ? Icons.block : Icons.check, size: 16, color: context.paper.core) : null,
      selectedColor: exclude ? context.paper.ink : context.paper.cinnabarDeep,
      labelStyle: TextStyle(
        fontFamily: Paper.serif,
        color: on ? context.paper.core : context.paper.ink,
        decoration: exclude ? TextDecoration.lineThrough : null,
        decorationColor: context.paper.core,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: (_) => onTap(),
    );
  }
}

/// Nhóm lựa chọn ngắn (tình trạng, thể loại…) hiện hết dạng chip.
class _ChipGroup extends StatelessWidget {
  const _ChipGroup({required this.state, required this.group});

  final _FilterSearchPageState state;
  final FilterGroup group;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final count = state._picks[g.key]?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupTitle(g.title, count: g.single ? 0 : count),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (g.single)
              _OptionChip(
                label: context.l10n.filterAny,
                pick: count == 0 ? _Pick.include : _Pick.none,
                onTap: () => state._clearGroup(g),
              ),
            for (final o in g.options)
              _OptionChip(label: o.label, pick: state._pick(g, o.value), onTap: () => state._cycle(g, o.value)),
          ],
        ),
      ],
    );
  }
}

/// Nhóm nhiều lựa chọn (tag): ô tìm, các mục gập lại được, chạm hai lần để loại.
class _TagGroup extends StatelessWidget {
  const _TagGroup({required this.state, required this.group, required this.section});
  final FilterSection? section;

  final _FilterSearchPageState state;
  final FilterGroup group;

  static const _accented = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  static const _plain = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

  /// Chữ thường, bỏ dấu tiếng Việt: gõ "kiem" vẫn ra "Kiếm".
  static String _fold(String s) {
    final out = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = _accented.indexOf(ch);
      out.write(i < 0 ? ch : _plain[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final g = group;
    final q = _fold(state._tagQuery.text.trim());
    final picks = state._picks[g.key] ?? const <String, _Pick>{};

    Widget chips(Iterable<FilterOption> options) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          _OptionChip(label: o.label, pick: state._pick(g, o.value), onTap: () => state._cycle(g, o.value)),
      ],
    );

    if (section case final s?) {
      return Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('${g.key}/${s.title}'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 12),
          dense: true,
          title: Row(
            children: [
              Flexible(
                child: Text(
                  s.title.isEmpty ? g.title : s.title,
                  style: TextStyle(fontFamily: Paper.serif, color: context.paper.ink, fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text('${s.options.length}', style: TextStyle(color: context.paper.inkFaint, fontSize: 12)),
              if (s.options.any((o) => picks.containsKey(o.value))) ...[
                const SizedBox(width: 8),
                _CountBadge(s.options.where((o) => picks.containsKey(o.value)).length),
              ],
            ],
          ),
          expandedAlignment: Alignment.centerLeft,
          children: [Builder(builder: (_) => chips(s.options))],
        ),
      );
    }
    Widget? body;
    if (q.isNotEmpty) {
      // Đang tìm: gộp các mục thành một danh sách phẳng.
      final hits = g.options.where((o) => _fold(o.label).contains(q)).toList();
      body = Padding(
        padding: const EdgeInsets.only(top: 8),
        child: hits.isEmpty ? Text(l10n.filterNoTagMatch, style: TextStyle(color: context.paper.inkSoft)) : chips(hits),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupTitle(g.title, count: picks.length),
        if (g.excludeKey != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(l10n.filterTagHint, style: TextStyle(color: context.paper.inkSoft, fontSize: 13)),
          ),
        TextField(
          controller: state._tagQuery,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.sell_outlined),
            hintText: l10n.filterTagSearch,
            isDense: true,
            suffixIcon: q.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: state._tagQuery.clear),
          ),
        ),
        ?body,
      ],
    );
  }
}

/// Các lựa chọn đang bật, chạm để bỏ: xem nhanh bộ lọc mà không phải mở từng mục.
/// Các lựa chọn đang bật thành một dải cuộn ngang ở thanh dưới, chạm × để bỏ.
/// Nằm ở thanh cố định để danh sách phía trên không bị xô khi chọn.
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.state});

  final _FilterSearchPageState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picks = [
      for (final g in state._filters.groups)
        for (final o in g.options)
          if (state._pick(g, o.value) case final pick when pick != _Pick.none) (g, o, pick),
    ];
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: picks.length,
        itemBuilder: (context, i) {
          final (g, o, pick) = picks[i];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InputChip(
              label: Text(pick == _Pick.exclude ? l10n.filterExcluded(o.label) : o.label),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              avatar: Icon(
                pick == _Pick.exclude ? Icons.block : Icons.check,
                size: 16,
                color: pick == _Pick.exclude ? context.paper.ink : context.paper.cinnabarDeep,
              ),
              onDeleted: () => state._set(g, o.value, _Pick.none),
            ),
          );
        },
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.state, required this.count, required this.onClear, required this.onSearch});

  final _FilterSearchPageState state;
  final int count;
  final VoidCallback? onClear;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PaperBackground(
      color: context.paper.pageLight,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count > 0) ...[const SizedBox(height: 8), _ActiveFilters(state: state)],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  PaperButton.plain(
                    icon: const Icon(Icons.filter_alt_off_outlined),
                    label: Text(l10n.filterClear),
                    onPressed: onClear,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PaperButton(
                      icon: const Icon(Icons.search),
                      label: Text(count > 0 ? l10n.filterApplyCount(count) : l10n.filterApply),
                      onPressed: onSearch,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
