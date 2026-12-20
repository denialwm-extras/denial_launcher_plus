part of 'launcher_plus.dart';

const powerNames = <String, String>{
  'suspend': 'Sleep',
  'hibernate': 'Hibernate',
  'reboot': 'Restart',
  'powerOff': 'Shut down',
  'session': 'Session',
  'lock': 'Lock',
  'logout': 'Log out',
  'restartDenial': 'Restart Denial',
};
const powerIcons = <String, IconData>{
  'suspend': Icons.bedtime_rounded,
  'hibernate': Icons.bedtime_rounded,
  'reboot': Icons.restart_alt_rounded,
  'powerOff': Icons.power_settings_new_rounded,
  'session': Icons.person_rounded,
  'lock': Icons.lock_rounded,
  'logout': Icons.logout_rounded,
  'restartDenial': Icons.restart_alt_rounded,
};
List<String> powerOrder(String value) {
  return favoritesCodec
      .decode(value)
      .where(powerNames.containsKey)
      .toSet()
      .toList();
}

class _SessionControls extends ConsumerStatefulWidget {
  const _SessionControls();
  @override
  ConsumerState<_SessionControls> createState() => _SessionControlsState();
}

class _SessionControlsState extends ConsumerState<_SessionControls> {
  bool _menu = false;
  final FocusNode _cancel = FocusNode(debugLabel: 'power-cancel');
  SessionPowerAction? _lastConfirmation;
  @override
  void dispose() {
    _cancel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = powerOrder(watchOption(ref, LauncherOptions.powerButtons));
    if (order.isEmpty) return const SizedBox.shrink();
    final state = ref.watch(sessionPowerProvider);
    final controller = ref.read(sessionPowerProvider.notifier);
    final labels = watchOption(ref, LauncherOptions.buttonLabels);
    final confirmation = state.confirmationAction;
    final menuIds = powerOrder(watchOption(ref, LauncherOptions.powerMenu));
    final buttons = order.where((id) => !menuIds.contains(id)).toList();
    if (menuIds.isNotEmpty && !buttons.contains('session')) {
      buttons.add('session');
    }
    if (confirmation != _lastConfirmation) {
      _lastConfirmation = confirmation;
      if (confirmation != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _cancel.requestFocus();
        });
      }
    }
    Widget button(String id) {
      final action = id == 'session'
          ? null
          : SessionPowerAction.values.byName(id);
      final availability = action == null
          ? null
          : state.availabilityFor(action);
      final enabled =
          !state.busy &&
          confirmation == null &&
          (availability?.enabled ?? true);
      return _Pressable(
        label:
            availability?.unavailableReason ??
            localText(context, powerNames[id]!),
        onPressed: enabled
            ? () {
                if (action == null) {
                  setState(() => _menu = !_menu);
                } else {
                  unawaited(controller.request(action));
                }
              }
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              powerIcons[id],
              size: 18,
              color: context.shellColors.textPrimary,
            ),
            if (labels) ...[
              const SizedBox(width: 4),
              Text(localText(context, powerNames[id]!)),
            ],
          ],
        ),
      );
    }

    return FocusScope(
      debugLabel: 'launcher-power-scope',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (confirmation != null)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                Text(
                  '${localText(context, powerNames[confirmation.name]!)}? ${localText(context, 'Open apps may close.')}',
                ),
                _Pressable(
                  label: 'Cancel',
                  focusNode: _cancel,
                  onPressed: controller.cancelConfirmation,
                  child: Text(localText(context, 'Cancel')),
                ),
                _Pressable(
                  label: 'Confirm',
                  onPressed: state.busy
                      ? null
                      : () => unawaited(controller.confirm()),
                  child: Text(localText(context, 'Confirm')),
                ),
              ],
            )
          else
            LayoutBuilder(
              builder: (context, bounds) {
                final overflow =
                    buttons.length * (labels ? 120 : 64) > bounds.maxWidth;
                final shown = overflow ? ['session'] : buttons;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final id in shown)
                      Padding(
                        padding: const EdgeInsets.all(2),
                        child: button(id),
                      ),
                  ],
                );
              },
            ),
          if (_menu && confirmation == null)
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final id in {
                  ...order.where((id) => id != 'session'),
                  ...menuIds,
                })
                  button(id),
              ],
            ),
          if (state.error != null)
            Text(state.error!, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _PowerOrderRow extends StatefulWidget {
  const _PowerOrderRow({
    required this.id,
    required this.index,
    required this.count,
    required this.onMove,
  });
  final String id;
  final int index, count;
  final ValueChanged<int> onMove;
  @override
  State<_PowerOrderRow> createState() => _PowerOrderRowState();
}

class _PowerOrderRowState extends State<_PowerOrderRow> {
  double _drag = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragUpdate: (d) => setState(() => _drag += d.delta.dy),
    onVerticalDragCancel: () => setState(() => _drag = 0),
    onVerticalDragEnd: (_) {
      final target = (widget.index + (_drag / 42).round()).clamp(
        0,
        widget.count - 1,
      );
      setState(() => _drag = 0);
      widget.onMove(target);
    },
    child: Transform.translate(
      offset: Offset(0, _drag),
      child: SizedBox(
        height: 42,
        child: Row(
          children: [
            Icon(
              Icons.drag_handle_rounded,
              size: 18,
              color: context.shellColors.textSecondary,
            ),
            Expanded(
              child: Text(
                powerNames[widget.id]!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            _IconButton(
              icon: Icons.arrow_upward_rounded,
              label: 'Move earlier',
              onPressed: widget.index == 0
                  ? null
                  : () => widget.onMove(widget.index - 1),
            ),
            _IconButton(
              icon: Icons.arrow_downward_rounded,
              label: 'Move later',
              onPressed: widget.index == widget.count - 1
                  ? null
                  : () => widget.onMove(widget.index + 1),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Same-sized drag placeholder: no geometry or settings writes during drag.
class _ReorderRow extends StatefulWidget {
  const _ReorderRow({
    super.key,
    required this.index,
    required this.count,
    required this.height,
    required this.onMove,
    required this.child,
  });
  final int index, count;
  final double height;
  final ValueChanged<int> onMove;
  final Widget child;
  @override
  State<_ReorderRow> createState() => _ReorderRowState();
}

class _ReorderRowState extends State<_ReorderRow> {
  double _drag = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragUpdate: (d) => setState(() => _drag += d.delta.dy),
    onVerticalDragCancel: () => setState(() => _drag = 0),
    onVerticalDragEnd: (_) {
      final target = (widget.index + (_drag / widget.height).round()).clamp(
        0,
        widget.count - 1,
      );
      setState(() => _drag = 0);
      if (target != widget.index) widget.onMove(target);
    },
    child: Transform.translate(offset: Offset(0, _drag), child: widget.child),
  );
}
