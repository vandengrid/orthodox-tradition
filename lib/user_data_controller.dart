import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A favorited prayer, identified by its universal [uid] and [kind] (the same
/// pair the reader resolves by), with a [name] snapshot for the list label.
@immutable
class PrayerFavorite {
  final String kind; // 'pr' | 'ak'
  final String uid;
  final String name;

  /// The language the [name] snapshot was captured in (`ru` | `cs` | `en`), so
  /// the favorites list can pick the Church Slavonic font for a `cs` title.
  final String lang;

  const PrayerFavorite(
      {required this.kind,
      required this.uid,
      required this.name,
      required this.lang});

  Map<String, Object?> toJson() =>
      {'kind': kind, 'uid': uid, 'name': name, 'lang': lang};

  static PrayerFavorite? fromJson(Map<String, Object?> j) {
    final kind = j['kind'], uid = j['uid'], name = j['name'], lang = j['lang'];
    if (kind is String && uid is String && name is String) {
      return PrayerFavorite(
          kind: kind, uid: uid, name: name, lang: lang is String ? lang : 'ru');
    }
    return null;
  }
}

/// A reference to one Bible chapter — used both as a favorite and as a reading
/// history entry. Identity is `(translation, bookId, chapterId)`; [bookName] and
/// [chapterName] are display snapshots, and [scroll] is the saved vertical pixel
/// offset (0 for a bare favorite).
@immutable
class BibleMark {
  final String translation;
  final int bookId;
  final int chapterId; // the chapter number (bible_book.chapter_id)
  final String bookName;
  final String chapterName;
  final double scroll;

  const BibleMark({
    required this.translation,
    required this.bookId,
    required this.chapterId,
    required this.bookName,
    required this.chapterName,
    this.scroll = 0,
  });

  bool sameChapter(BibleMark o) =>
      translation == o.translation &&
      bookId == o.bookId &&
      chapterId == o.chapterId;

  BibleMark withScroll(double s) => BibleMark(
        translation: translation,
        bookId: bookId,
        chapterId: chapterId,
        bookName: bookName,
        chapterName: chapterName,
        scroll: s,
      );

  Map<String, Object?> toJson() => {
        't': translation,
        'b': bookId,
        'c': chapterId,
        'bn': bookName,
        'cn': chapterName,
        's': scroll,
      };

  static BibleMark? fromJson(Map<String, Object?> j) {
    final t = j['t'], b = j['b'], c = j['c'], bn = j['bn'], cn = j['cn'];
    final s = j['s'];
    if (t is String && b is int && c is int && bn is String && cn is String) {
      return BibleMark(
        translation: t,
        bookId: b,
        chapterId: c,
        bookName: bn,
        chapterName: cn,
        scroll: s is num ? s.toDouble() : 0,
      );
    }
    return null;
  }
}

/// Per-device user data that is *not* app settings: favorited prayers, favorited
/// Bible chapters, and Bible reading history (the last [historyLimit] chapters,
/// with scroll positions, newest first).
///
/// Stored as JSON in [SharedPreferences], structured like [SettingsController]:
/// a persisted, fail-soft singleton. An unreadable store degrades to empty lists
/// rather than taking down launch, and a failed write still applies for the
/// session. Bundled content is read-only, so none of this lives in the DB.
class UserDataController extends ChangeNotifier {
  UserDataController._();

  static final UserDataController instance = UserDataController._();

  static const prayerFavoritesKey = 'prayer_favorites';
  static const bibleFavoritesKey = 'bible_favorites';
  static const bibleHistoryKey = 'bible_history';

  /// How many recent Bible chapters the history keeps ("last 20").
  static const historyLimit = 20;

  List<PrayerFavorite> _prayerFavorites = [];
  List<BibleMark> _bibleFavorites = [];
  List<BibleMark> _bibleHistory = [];

  List<PrayerFavorite> get prayerFavorites =>
      List.unmodifiable(_prayerFavorites);
  List<BibleMark> get bibleFavorites => List.unmodifiable(_bibleFavorites);

  /// Reading history, newest first, capped at [historyLimit].
  List<BibleMark> get bibleHistory => List.unmodifiable(_bibleHistory);

  /// The chapter to resume — the most recently opened one, or null if none.
  BibleMark? get bibleContinue =>
      _bibleHistory.isEmpty ? null : _bibleHistory.first;

  bool isPrayerFavorite(String kind, String uid) =>
      _prayerFavorites.any((f) => f.kind == kind && f.uid == uid);

  bool isBibleFavorite(String translation, int bookId, int chapterId) =>
      _bibleFavorites.any((f) =>
          f.translation == translation &&
          f.bookId == bookId &&
          f.chapterId == chapterId);

  /// Reads the stored data. Never throws.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prayerFavorites =
          _decode(prefs.getString(prayerFavoritesKey), PrayerFavorite.fromJson);
      _bibleFavorites =
          _decode(prefs.getString(bibleFavoritesKey), BibleMark.fromJson);
      _bibleHistory =
          _decode(prefs.getString(bibleHistoryKey), BibleMark.fromJson);
    } catch (error) {
      debugPrint('STATUS: user data unreadable, using empty ($error)');
      _prayerFavorites = [];
      _bibleFavorites = [];
      _bibleHistory = [];
    }
    notifyListeners();
  }

  /// Adds or removes a prayer favorite (newest first). No-ops for an unknown
  /// state are impossible — it is a pure toggle.
  void togglePrayerFavorite(String kind, String uid, String name,
      {String lang = 'ru'}) {
    final i =
        _prayerFavorites.indexWhere((f) => f.kind == kind && f.uid == uid);
    if (i >= 0) {
      _prayerFavorites.removeAt(i);
    } else {
      _prayerFavorites.insert(
          0, PrayerFavorite(kind: kind, uid: uid, name: name, lang: lang));
    }
    notifyListeners();
    _persist(prayerFavoritesKey, _prayerFavorites.map((f) => f.toJson()));
  }

  void removePrayerFavorite(String kind, String uid) {
    _prayerFavorites.removeWhere((f) => f.kind == kind && f.uid == uid);
    notifyListeners();
    _persist(prayerFavoritesKey, _prayerFavorites.map((f) => f.toJson()));
  }

  /// Adds or removes a Bible chapter favorite (newest first). The stored mark
  /// carries no scroll (a favorite is a chapter, not a position).
  void toggleBibleFavorite(BibleMark mark) {
    final i = _bibleFavorites.indexWhere((f) => f.sameChapter(mark));
    if (i >= 0) {
      _bibleFavorites.removeAt(i);
    } else {
      _bibleFavorites.insert(0, mark.withScroll(0));
    }
    notifyListeners();
    _persist(bibleFavoritesKey, _bibleFavorites.map((f) => f.toJson()));
  }

  void removeBibleFavorite(BibleMark mark) {
    _bibleFavorites.removeWhere((f) => f.sameChapter(mark));
    notifyListeners();
    _persist(bibleFavoritesKey, _bibleFavorites.map((f) => f.toJson()));
  }

  /// Records that a chapter was opened.
  ///
  /// Normally the chapter moves to the front of the history, any older visit to
  /// the same chapter is dropped, and the list is capped at [historyLimit].
  ///
  /// **Consecutive reading is collapsed:** when the newly-opened chapter directly
  /// continues the current head — same translation and book, one chapter apart in
  /// either direction — the head is *replaced in place* instead of a new row
  /// being pushed. So paging 1→2→3→4 leaves a single row showing the latest
  /// chapter (4 on top), not four rows. A jump (any non-adjacent chapter) starts
  /// a fresh row, and reading on from there collapses onto that one.
  void recordBibleOpen(BibleMark mark) {
    final head = _bibleHistory.isEmpty ? null : _bibleHistory.first;
    if (head != null && _isConsecutive(head, mark)) {
      _bibleHistory[0] = mark;
      // Preserve the no-duplicates invariant if this chapter also sits deeper
      // (e.g. reading back down onto a chapter visited separately before).
      for (var i = _bibleHistory.length - 1; i >= 1; i--) {
        if (_bibleHistory[i].sameChapter(mark)) _bibleHistory.removeAt(i);
      }
    } else {
      _bibleHistory.removeWhere((e) => e.sameChapter(mark));
      _bibleHistory.insert(0, mark);
      if (_bibleHistory.length > historyLimit) {
        _bibleHistory = _bibleHistory.sublist(0, historyLimit);
      }
    }
    notifyListeners();
    _persist(bibleHistoryKey, _bibleHistory.map((f) => f.toJson()));
  }

  /// Whether [b] directly continues [a] as a consecutive read: the same
  /// translation and book, one chapter apart (forward or back).
  static bool _isConsecutive(BibleMark a, BibleMark b) =>
      a.translation == b.translation &&
      a.bookId == b.bookId &&
      (a.chapterId - b.chapterId).abs() == 1;

  /// Saves the scroll position of a chapter already in the history. Does not
  /// notify — a position change reorders nothing and must not rebuild the lists;
  /// it only needs to survive to the next launch. A sub-pixel move is ignored.
  void updateBibleScroll(
      String translation, int bookId, int chapterId, double scroll) {
    final i = _bibleHistory.indexWhere((e) =>
        e.translation == translation &&
        e.bookId == bookId &&
        e.chapterId == chapterId);
    if (i < 0) return;
    if ((_bibleHistory[i].scroll - scroll).abs() < 1) return;
    _bibleHistory[i] = _bibleHistory[i].withScroll(scroll);
    _persist(bibleHistoryKey, _bibleHistory.map((f) => f.toJson()));
  }

  void removeBibleHistoryEntry(BibleMark mark) {
    final before = _bibleHistory.length;
    _bibleHistory.removeWhere((e) => e.sameChapter(mark));
    if (_bibleHistory.length == before) return;
    notifyListeners();
    _persist(bibleHistoryKey, _bibleHistory.map((f) => f.toJson()));
  }

  void clearBibleHistory() {
    if (_bibleHistory.isEmpty) return;
    _bibleHistory = [];
    notifyListeners();
    _persist(bibleHistoryKey, const []);
  }

  static List<T> _decode<T>(
      String? stored, T? Function(Map<String, Object?>) fromJson) {
    if (stored == null || stored.isEmpty) return [];
    try {
      final raw = jsonDecode(stored);
      if (raw is! List) return [];
      final out = <T>[];
      for (final e in raw) {
        if (e is Map) {
          final v = fromJson(e.cast<String, Object?>());
          if (v != null) out.add(v);
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<void> _persist(String key, Iterable<Object?> data) async {
    // Apply/notify happen at the call site first; the write is off the critical
    // path and fails soft, like the settings writer.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(data.toList()));
    } catch (error, stack) {
      debugPrint('STATUS: user data "$key" not persisted ($error)');
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'orthodox_way',
        context: ErrorDescription('persisting the "$key" user data'),
        silent: true,
      ));
    }
  }

  @visibleForTesting
  void resetForTest() {
    _prayerFavorites = [];
    _bibleFavorites = [];
    _bibleHistory = [];
    notifyListeners();
  }
}
