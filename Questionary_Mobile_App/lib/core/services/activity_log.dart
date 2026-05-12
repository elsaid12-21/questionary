import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../preferences/preferences_provider.dart';

/// Categorises a recent-activity entry. Used for the icon/colour mapping
/// on the home page.
enum ActivityKind {
  cardReviewed,
  deckGenerated,
  deckDeleted,
  quizCompleted,
  quizGenerated,
  quizDeleted,
  summaryGenerated,
  summaryOpened,
  summaryDeleted,
  fileUploaded,
  fileDeleted,
  folderCreated,
  folderRenamed,
  folderDeleted,
}

/// One row in the recent-activity feed.
class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.timestamp,
    this.subtitle,
    this.targetId,
    this.targetKind,
  });

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    return ActivityEntry(
      id: (json['id'] as String?) ?? '',
      kind: ActivityKind.values.firstWhere(
        (k) => k.name == (json['kind'] as String?),
        orElse: () => ActivityKind.cardReviewed,
      ),
      title: (json['title'] as String?) ?? '',
      subtitle: json['subtitle'] as String?,
      targetId: json['targetId'] as String?,
      targetKind: json['targetKind'] as String?,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        if (subtitle != null) 'subtitle': subtitle,
        if (targetId != null) 'targetId': targetId,
        if (targetKind != null) 'targetKind': targetKind,
        'timestamp': timestamp.toIso8601String(),
      };

  final String id;
  final ActivityKind kind;
  final String title;
  final String? subtitle;

  /// Optional reference to the underlying entity (deck id, set id, etc.).
  final String? targetId;

  /// `'deck' | 'set' | 'summary' | 'file' | 'folder'` — used by the home
  /// page row's 3-dot menu to dispatch deletes.
  final String? targetKind;

  final DateTime timestamp;
}

/// Snapshot the home page reads.
class ActivitySnapshot {
  const ActivitySnapshot({
    required this.streakDays,
    required this.cardsReviewed,
    required this.quizzesCompleted,
    required this.summariesOpened,
    required this.recent,
    required this.lastActiveDate,
  });

  static const empty = ActivitySnapshot(
    streakDays: 0,
    cardsReviewed: 0,
    quizzesCompleted: 0,
    summariesOpened: 0,
    recent: [],
    lastActiveDate: null,
  );

  final int streakDays;
  final int cardsReviewed;
  final int quizzesCompleted;
  final int summariesOpened;
  final List<ActivityEntry> recent;
  final DateTime? lastActiveDate;
}

/// `SharedPreferences`-backed activity log.
///
/// All keys are namespaced under `activity.*` so they can be wiped wholesale
/// on logout without touching unrelated app prefs.
class ActivityLog {
  ActivityLog(this._prefs);

  final SharedPreferences _prefs;

  static const _kCardsReviewed = 'activity.cardsReviewed';
  static const _kQuizzesCompleted = 'activity.quizzesCompleted';
  static const _kSummariesOpened = 'activity.summariesOpened';
  static const _kStreakDays = 'activity.streakDays';
  static const _kLastActiveDate = 'activity.lastActiveDate'; // yyyy-MM-dd
  static const _kRecentEntries = 'activity.recentEntries'; // JSON array

  static const _maxRecent = 30;

  ActivitySnapshot snapshot() {
    final raw = _prefs.getString(_kRecentEntries);
    final entries = <ActivityEntry>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              entries
                  .add(ActivityEntry.fromJson(Map<String, dynamic>.from(item)));
            }
          }
        }
      } catch (e) {
        developer.log('activity.snapshot decode failed: $e', name: 'Activity');
      }
    }
    final lastDateStr = _prefs.getString(_kLastActiveDate);
    final lastDate =
        lastDateStr == null ? null : DateTime.tryParse(lastDateStr);
    return ActivitySnapshot(
      streakDays: _prefs.getInt(_kStreakDays) ?? 0,
      cardsReviewed: _prefs.getInt(_kCardsReviewed) ?? 0,
      quizzesCompleted: _prefs.getInt(_kQuizzesCompleted) ?? 0,
      summariesOpened: _prefs.getInt(_kSummariesOpened) ?? 0,
      recent: entries,
      lastActiveDate: lastDate,
    );
  }

  Future<void> _bumpStreak() async {
    final today = _today();
    final lastStr = _prefs.getString(_kLastActiveDate);
    final last = lastStr == null ? null : DateTime.tryParse(lastStr);
    int streak = _prefs.getInt(_kStreakDays) ?? 0;
    if (last == null) {
      streak = 1;
    } else {
      final lastDay = DateTime(last.year, last.month, last.day);
      final diff = today.difference(lastDay).inDays;
      if (diff == 0) {
        // Already counted today.
      } else if (diff == 1) {
        streak += 1;
      } else if (diff > 1) {
        streak = 1;
      }
    }
    await _prefs.setInt(_kStreakDays, streak);
    await _prefs.setString(
      _kLastActiveDate,
      _formatDate(today),
    );
  }

  Future<void> incrementCardsReviewed([int by = 1]) async {
    final current = _prefs.getInt(_kCardsReviewed) ?? 0;
    await _prefs.setInt(_kCardsReviewed, current + by);
    await _bumpStreak();
  }

  Future<void> incrementQuizzesCompleted([int by = 1]) async {
    final current = _prefs.getInt(_kQuizzesCompleted) ?? 0;
    await _prefs.setInt(_kQuizzesCompleted, current + by);
    await _bumpStreak();
  }

  Future<void> incrementSummariesOpened([int by = 1]) async {
    final current = _prefs.getInt(_kSummariesOpened) ?? 0;
    await _prefs.setInt(_kSummariesOpened, current + by);
    await _bumpStreak();
  }

  Future<void> recordEvent({
    required ActivityKind kind,
    required String title,
    String? subtitle,
    String? targetId,
    String? targetKind,
    bool bumpStreak = true,
  }) async {
    final entry = ActivityEntry(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      kind: kind,
      title: title,
      subtitle: subtitle,
      targetId: targetId,
      targetKind: targetKind,
      timestamp: DateTime.now(),
    );
    final current = snapshot().recent;
    final next = [entry, ...current].take(_maxRecent).toList();
    await _prefs.setString(
      _kRecentEntries,
      jsonEncode([for (final e in next) e.toJson()]),
    );
    if (bumpStreak) await _bumpStreak();
  }

  /// Drops a recent entry by its id (used when the home page row's 3-dot
  /// menu deletes the underlying entity).
  Future<void> removeEntry(String id) async {
    final current = snapshot().recent;
    final next = current.where((e) => e.id != id).toList();
    await _prefs.setString(
      _kRecentEntries,
      jsonEncode([for (final e in next) e.toJson()]),
    );
  }

  /// Removes any recent entry that points at [targetId].
  Future<void> removeEntriesForTarget(String targetId) async {
    final current = snapshot().recent;
    final next = current.where((e) => e.targetId != targetId).toList();
    await _prefs.setString(
      _kRecentEntries,
      jsonEncode([for (final e in next) e.toJson()]),
    );
  }

  Future<void> clear() async {
    await _prefs.remove(_kCardsReviewed);
    await _prefs.remove(_kQuizzesCompleted);
    await _prefs.remove(_kSummariesOpened);
    await _prefs.remove(_kStreakDays);
    await _prefs.remove(_kLastActiveDate);
    await _prefs.remove(_kRecentEntries);
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}

final activityLogProvider = Provider<ActivityLog>((ref) {
  return ActivityLog(ref.watch(sharedPreferencesProvider));
});

class ActivityController extends StateNotifier<ActivitySnapshot> {
  ActivityController(this._log) : super(_log.snapshot());

  final ActivityLog _log;

  Future<void> recordCardReviewed({String? deckId, String? deckTitle}) async {
    await _log.incrementCardsReviewed();
    if (deckId != null && deckTitle != null) {
      await _log.recordEvent(
        kind: ActivityKind.cardReviewed,
        title: 'Reviewed a card · $deckTitle',
        targetId: deckId,
        targetKind: 'deck',
        bumpStreak: false,
      );
    }
    _refresh();
  }

  Future<void> recordCardsReviewedBatch({
    required int count,
    String? deckId,
    String? deckTitle,
  }) async {
    if (count <= 0) return;
    await _log.incrementCardsReviewed(count);
    await _log.recordEvent(
      kind: ActivityKind.cardReviewed,
      title:
          'Reviewed $count ${count == 1 ? 'card' : 'cards'}${deckTitle != null ? ' · $deckTitle' : ''}',
      targetId: deckId,
      targetKind: 'deck',
      bumpStreak: false,
    );
    _refresh();
  }

  Future<void> recordQuizCompleted({
    required String setId,
    required String setTitle,
    int? scorePercent,
  }) async {
    await _log.incrementQuizzesCompleted();
    await _log.recordEvent(
      kind: ActivityKind.quizCompleted,
      title: 'Completed quiz · $setTitle',
      subtitle: scorePercent != null ? 'Score $scorePercent%' : null,
      targetId: setId,
      targetKind: 'set',
      bumpStreak: false,
    );
    _refresh();
  }

  Future<void> recordQuizGenerated({
    required String setId,
    required String setTitle,
    required int questionsCreated,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.quizGenerated,
      title: 'Generated quiz · $setTitle',
      subtitle: '$questionsCreated questions',
      targetId: setId,
      targetKind: 'set',
    );
    _refresh();
  }

  Future<void> recordDeckGenerated({
    required String deckId,
    required String deckTitle,
    required int cardsCreated,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.deckGenerated,
      title: 'Generated deck · $deckTitle',
      subtitle: '$cardsCreated cards',
      targetId: deckId,
      targetKind: 'deck',
    );
    _refresh();
  }

  Future<void> recordSummaryGenerated({
    required String summaryId,
    required String title,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.summaryGenerated,
      title: 'Generated summary · $title',
      targetId: summaryId,
      targetKind: 'summary',
    );
    _refresh();
  }

  Future<void> recordSummaryOpened({
    required String summaryId,
    required String title,
  }) async {
    await _log.incrementSummariesOpened();
    await _log.recordEvent(
      kind: ActivityKind.summaryOpened,
      title: 'Read summary · $title',
      targetId: summaryId,
      targetKind: 'summary',
      bumpStreak: false,
    );
    _refresh();
  }

  Future<void> recordFileUploaded({
    required String fileId,
    required String filename,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.fileUploaded,
      title: 'Uploaded · $filename',
      targetId: fileId,
      targetKind: 'file',
    );
    _refresh();
  }

  Future<void> recordFileDeleted({
    required String fileId,
    required String filename,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.fileDeleted,
      title: 'Deleted file · $filename',
      targetId: fileId,
      targetKind: 'file',
      bumpStreak: false,
    );
    await _log.removeEntriesForTarget(fileId);
    _refresh();
  }

  Future<void> recordFolderCreated(String folderName) async {
    await _log.recordEvent(
      kind: ActivityKind.folderCreated,
      title: 'New folder · $folderName',
      targetKind: 'folder',
    );
    _refresh();
  }

  Future<void> recordFolderRenamed({
    required String fromName,
    required String toName,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.folderRenamed,
      title: 'Renamed folder · $fromName → $toName',
      targetKind: 'folder',
    );
    _refresh();
  }

  Future<void> recordFolderDeleted(String folderName) async {
    await _log.recordEvent(
      kind: ActivityKind.folderDeleted,
      title: 'Deleted folder · $folderName',
      targetKind: 'folder',
      bumpStreak: false,
    );
    _refresh();
  }

  Future<void> recordDeckDeleted({
    required String deckId,
    required String deckTitle,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.deckDeleted,
      title: 'Deleted deck · $deckTitle',
      targetId: deckId,
      targetKind: 'deck',
      bumpStreak: false,
    );
    await _log.removeEntriesForTarget(deckId);
    _refresh();
  }

  Future<void> recordQuizDeleted({
    required String setId,
    required String setTitle,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.quizDeleted,
      title: 'Deleted quiz · $setTitle',
      targetId: setId,
      targetKind: 'set',
      bumpStreak: false,
    );
    await _log.removeEntriesForTarget(setId);
    _refresh();
  }

  Future<void> recordSummaryDeleted({
    required String summaryId,
    required String title,
  }) async {
    await _log.recordEvent(
      kind: ActivityKind.summaryDeleted,
      title: 'Deleted summary · $title',
      targetId: summaryId,
      targetKind: 'summary',
      bumpStreak: false,
    );
    await _log.removeEntriesForTarget(summaryId);
    _refresh();
  }

  Future<void> removeEntry(String id) async {
    await _log.removeEntry(id);
    _refresh();
  }

  Future<void> resetAll() async {
    await _log.clear();
    _refresh();
  }

  void _refresh() {
    state = _log.snapshot();
  }
}

final activityControllerProvider =
    StateNotifierProvider<ActivityController, ActivitySnapshot>((ref) {
  return ActivityController(ref.watch(activityLogProvider));
});
