/// Explicit deletions only. Reads are pure and never repair stored data.
library;

import 'dart:convert';

import 'tabs.dart';

const maximumDeletedTabs = 30;

final class DeletedTab {
  const DeletedTab({
    required this.sequence,
    required this.timestamp,
    required this.index,
    required this.tab,
  });
  final int sequence, timestamp, index;
  final LauncherTab tab;
  String get key => '$sequence:$timestamp';
  Map<String, Object> toJson() => {
    'sequence': sequence,
    'timestamp': timestamp,
    'index': index,
    'tab': tab.toJson(),
  };
}

final class TabJournal {
  const TabJournal(this.records, {this.valid = true});
  final List<DeletedTab> records;
  final bool valid;
  static TabJournal read(String raw) {
    if (raw.trim().isEmpty) return const TabJournal([]);
    try {
      final parsed = jsonDecode(raw);
      if (parsed is! List || parsed.length > maximumDeletedTabs) {
        return const TabJournal([], valid: false);
      }
      final records = <DeletedTab>[];
      final keys = <String>{};
      for (final row in parsed) {
        if (row is! Map ||
            row.keys.any(
              (k) => !['sequence', 'timestamp', 'index', 'tab'].contains(k),
            ) ||
            row['sequence'] is! int ||
            row['timestamp'] is! int ||
            row['index'] is! int ||
            row['index'] < 0 ||
            row['sequence'] < 1 ||
            row['timestamp'] < 0 ||
            row['tab'] is! Map) {
          return const TabJournal([], valid: false);
        }
        final tabs = TabsCodec.read(jsonEncode([row['tab']]));
        if (!TabsCodec.canEdit(jsonEncode([row['tab']])) ||
            tabs.fallback ||
            tabs.tabs.length != 1) {
          return const TabJournal([], valid: false);
        }
        final record = DeletedTab(
          sequence: row['sequence'],
          timestamp: row['timestamp'],
          index: row['index'],
          tab: tabs.tabs.single,
        );
        if (!keys.add(record.key)) return const TabJournal([], valid: false);
        records.add(record);
      }
      return TabJournal(List.unmodifiable(records));
    } on FormatException {
      return const TabJournal([], valid: false);
    }
  }

  String encode() => jsonEncode([for (final r in records) r.toJson()]);
  List<DeletedTab> eligible(List<LauncherTab> active) => [
    for (final r in records.reversed)
      if (!active.any((t) => t.id == r.tab.id)) r,
  ];

  /// The newest recoverable record of the Favorites tab, or null. It is the
  /// only record the menus and Settings offer; records of other tabs stay
  /// stored (their IDs stay reserved) and leave by the record limit.
  DeletedTab? favorites(List<LauncherTab> active) =>
      eligible(active).where((r) => r.tab.isFavorites).firstOrNull;
  TabJournal delete(LauncherTab tab, int index, int timestamp) {
    final next =
        records.fold<int>(0, (n, r) => r.sequence > n ? r.sequence : n) + 1;
    final all = [
      ...records,
      DeletedTab(sequence: next, timestamp: timestamp, index: index, tab: tab),
    ];
    return TabJournal(
      List.unmodifiable(
        all.skip((all.length - maximumDeletedTabs).clamp(0, all.length)),
      ),
    );
  }

  TabJournal consume(String key) =>
      TabJournal(List.unmodifiable(records.where((r) => r.key != key)));
}
