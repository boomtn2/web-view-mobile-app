import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';

enum MiraiPhase { sending, waiting, receiving }

/// Scope HTTP events to the reader or batch that started the request.
/// The Mirai client itself is shared with other features including speech.
class MiraiActivity extends ChangeNotifier {
  final _active = <Object, MiraiPhase>{};
  static final _key = Object();
  int _generation = 0;

  Future<T> track<T>(Future<T> Function() task) {
    final generation = _generation;
    return runZoned(task, zoneValues: {_key: () => generation == _generation ? this : null});
  }

  static void Function(MiraiPhase?)? begin() {
    final owner = (Zone.current[_key] as MiraiActivity? Function()?)?.call();
    if (owner == null) return null;
    final id = Object();
    final generation = owner._generation;
    void update(MiraiPhase? phase) {
      if (generation != owner._generation || owner._active[id] == phase) return;
      if (phase == null) {
        owner._active.remove(id);
      } else {
        owner._active[id] = phase;
      }
      owner.notifyListeners();
    }

    update(MiraiPhase.sending);
    return update;
  }

  String label(AppLocalizations l) {
    final labels = <String>[];
    for (final phase in MiraiPhase.values) {
      final count = _active.values.where((p) => p == phase).length;
      if (count == 0) continue;
      final text = switch (phase) {
        MiraiPhase.sending => l.sendingToMirai,
        MiraiPhase.waiting => l.miraiWaiting,
        MiraiPhase.receiving => l.miraiReceiving,
      };
      labels.add(_active.length > 1 ? '$count × $text' : text);
    }
    return labels.join('\n');
  }

  void reset() {
    _generation++;
    if (_active.isEmpty) return;
    _active.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _active.clear();
    super.dispose();
  }
}
