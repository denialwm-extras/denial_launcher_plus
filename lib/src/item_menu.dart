part of 'launcher_plus.dart';

/// One row of a right-click menu. The key is `menu-<id>`.
final class _MenuEntry {
  const _MenuEntry({
    required this.id,
    required this.label,
    required this.run,
    this.icon,
    this.checked,
    this.divider = false,
    this.submenu = false,
    this.keepOpen = false,
    this.enabled = true,
  });

  final String id;
  final String label;

  /// Rows that cannot run are left out, never shown disabled.
  final VoidCallback run;
  final IconData? icon;

  /// Non-null makes a check row: a check mark when true.
  final bool? checked;

  /// Draws a line above the row.
  final bool divider;

  /// Opens a submenu ("Tabs ▸").
  final bool submenu;

  /// The menu stays open after the row runs (submenu and Back).
  final bool keepOpen;
  final bool enabled;
}

/// The right-click menu of an app, a tab or the tab strip; the Menu key or
/// Shift+F10 opens it too.
class _ItemMenu extends StatelessWidget {
  const _ItemMenu({
    super.key,
    required this.entries,
    required this.highlighted,
    required this.onSelected,
  });

  static const double _width = 240;
  static const double _row = 40;
  static const double _padding = 6;
  static const double _divider = 9;

  static Size sizeFor(List<_MenuEntry> entries) => Size(
    _width,
    entries.fold<double>(0, (n, e) => n + (e.enabled ? _row : 64)) +
        entries.where((entry) => entry.divider).length * _divider +
        _padding * 2,
  );

  final List<_MenuEntry> entries;
  final int highlighted;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = _LauncherScope.of(context).strings;
    final theme = ShellTheme.of(context);
    final colors = context.shellColors;
    return Semantics(
      container: true,
      label: strings.itemMenu,
      child: Container(
        width: _width,
        padding: const EdgeInsets.all(_padding),
        decoration: BoxDecoration(
          color: theme.cardColor(colors.surfaceContainerHigh),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.hairline),
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < entries.length; index += 1) ...[
              if (entries[index].divider)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SizedBox(
                    height: 1,
                    child: ColoredBox(color: colors.hairlineSoft),
                  ),
                ),
              SizedBox(
                height: entries[index].enabled ? _row : 64,
                child: Builder(
                  builder: (rowContext) {
                    if (index == highlighted) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (rowContext.mounted) {
                          Scrollable.ensureVisible(rowContext);
                        }
                      });
                    }
                    return _entryRow(
                      context,
                      entries[index],
                      index == highlighted,
                      index,
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _entryRow(
    BuildContext context,
    _MenuEntry entry,
    bool highlighted,
    int index,
  ) {
    final colors = context.shellColors;
    final color = colors.textPrimary;
    final IconData? icon = entry.checked == null
        ? entry.icon
        : (entry.checked! ? Icons.check_rounded : null);
    final label = entry.label;
    return Semantics(
      checked: entry.checked,
      child: _Pressable(
        key: ValueKey<String>('menu-${entry.id}'),
        label: label,
        selected: highlighted,
        focusable: false,
        onPressed: entry.enabled ? () => onSelected(index) : null,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 16,
              child: icon == null ? null : Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: entry.enabled ? 1 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: color),
              ),
            ),
            if (entry.submenu)
              Icon(Icons.chevron_right_rounded, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}
