import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import 'network_status.dart';

/// Thông báo cố định trên đầu mọi màn hình khi các tác vụ mạng bị tạm dừng.
class NetworkBanner extends StatelessWidget {
  const NetworkBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final offline = context.select((NetworkCubit c) => c.state.offline);
    if (!offline) return const SizedBox.shrink();
    return IgnorePointer(
      child: Material(
        color: Theme.of(context).colorScheme.errorContainer,
        elevation: 2,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 42,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.wifi_off_rounded, size: 18, color: Theme.of(context).colorScheme.onErrorContainer),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.l10n.networkOfflineNotice,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
