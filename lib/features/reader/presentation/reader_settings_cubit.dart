import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/bootstrap.dart';
import '../domain/reader_settings.dart';

/// Cài đặt trình đọc cho toàn app; mỗi thay đổi được lưu lại.
class ReaderSettingsCubit extends Cubit<ReaderSettings> {
  ReaderSettingsCubit(this._repo, ReaderSettings initial) : super(initial);

  final ReaderSettingsRepository _repo;
  late final Future<void> _ready = _initialize();

  Future<void> ensureLoaded() => _ready;

  Future<void> _initialize() async {
    final saved = await guardInit('reader settings', _repo.load(), state);
    if (!isClosed) emit(saved);
  }

  /// `cubit.update((s) => s.copyWith(fontSize: 20))`
  void update(ReaderSettings Function(ReaderSettings s) change) {
    emit(change(state));
    unawaited(_repo.save(state));
  }

  void toggleNight() => update((s) => s.copyWith(theme: ReaderTheme.byId(s.theme.dark ? 'paper' : 'dark')));

  void nextMode() => update((s) => s.copyWith(mode: ReaderMode.values[(s.mode.index + 1) % ReaderMode.values.length]));
}
