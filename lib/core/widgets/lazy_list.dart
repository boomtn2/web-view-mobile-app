import 'package:material_ui/material_ui.dart';

/// Các hàng khác kiểu trong một biểu mẫu. Danh sách dữ liệu dài dùng
/// ListView.builder trực tiếp để không tạo một closure cho mỗi bản ghi.
ListView lazyList({required List<WidgetBuilder> rows, EdgeInsetsGeometry? padding}) =>
    ListView.builder(padding: padding, itemCount: rows.length, itemBuilder: (context, i) => rows[i](context));

SliverList lazySliver(List<WidgetBuilder> rows) =>
    SliverList.builder(itemCount: rows.length, itemBuilder: (context, i) => rows[i](context));
