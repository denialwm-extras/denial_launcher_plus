/// Keeps its options for someone who had this plugin as
/// `denial_launcher_plus`, its package name before Licorice Plugins.
library;

import 'dart:async';

import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _old = 'denial_launcher_plus.';
const _new = 'licorice_launcher_plus.';

String _renamed(String id) => _new + id.substring(_old.length);

/// The values saved under an old name that have none under the new one yet.
Map<String, Object> optionsToCarryOver(Map<String, Object> saved) => {
  for (final MapEntry(:key, :value) in saved.entries)
    if (key.startsWith(_old) && !saved.containsKey(_renamed(key)))
      _renamed(key): value,
};

/// Works from the moment it is made until [close]. Every screen may have one:
/// a second one finds nothing left to do.
class OldNames {
  OldNames(this._container) {
    _subscriptions.add(
      // Not at once: whoever hears of this change after us would get the old
      // values last.
      _container.listen(
        shellSettingsProvider,
        (_, _) => scheduleMicrotask(copy),
      ),
    );
    scheduleMicrotask(copy);
  }

  final ProviderContainer _container;
  final _subscriptions = <ProviderSubscription<Object?>>[];
  bool _closed = false;

  void close() {
    _closed = true;
    for (final subscription in _subscriptions) {
      subscription.close();
    }
  }

  bool _copying = false;

  /// For what must read the options before the next microtask, too. The old
  /// values stay, as Denial has no way to delete one. The new name wins from
  /// the first copy on.
  void copy() {
    if (_closed || _copying) return;
    final values = optionsToCarryOver(
      _container.read(shellSettingsProvider).plugins.values,
    );
    if (values.isEmpty) return;
    _copying = true;
    final controller = _container.read(shellSettingsProvider.notifier);
    values.forEach(controller.setPluginOption);
    _copying = false;
  }
}
