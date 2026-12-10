import 'package:flutter_bloc/flutter_bloc.dart';

/// Id nguồn đang chọn ở màn Khám phá (null: nguồn đầu tiên).
class ExploreCubit extends Cubit<String?> {
  ExploreCubit() : super(null);

  void select(String id) => emit(id);
}
