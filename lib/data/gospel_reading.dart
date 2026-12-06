import 'repository.dart';

/// A resolved scripture reading: the book [title] (for the reader's app bar),
/// the citation [reference] as-passed (shown as a subtitle), and the verse
/// [body] HTML. Kept separate so the reader can put the title in the app bar —
/// the same as the Bible reader — instead of baking it into the body.
///
/// [bookId] and [chapterId] are the reading's **starting** chapter (the Bible
/// book id and chapter number of the first citation), so the reader can bookmark
/// that chapter as an ordinary Bible favorite. Both are 0 when the reference
/// could not be parsed.
class GospelReadingResult {
  final String title;
  final String reference;
  final String body;
  final int bookId;
  final int chapterId;
  const GospelReadingResult({
    required this.title,
    required this.reference,
    required this.body,
    this.bookId = 0,
    this.chapterId = 0,
  });
}

/// Resolves a scripture reference such as "2 Тим.,IV:9-22" into the
/// corresponding verse text, by parsing the reference and slicing the chapter
/// text stored in `bible_book` (verses are marked with `<p>N` prefixes).
///
/// Ported from `GospelReadingActivity` (ParseShortNameGR / ParseTextGR /
/// RomanToArabic / FindDefis) in the original Android app.
class GospelReading {
  /// The Russian short book names the readings cite, indexed by Bible book id
  /// (the Synodal `_id`, which the WEB shares).
  static const bookShortNames = [
    '', 'Быт', 'Исх', 'Лев', 'Чис', 'Втор', 'Нав', 'Суд', 'Руфь', '1 Цар',
    '2 Цар', '3 Цар', '4 Цар', '1 Пар', '2 Пар', '1 Езд', 'Неем', 'Есф', 'Иов',
    'Пс', 'Притч', 'Еккл', 'Песн', 'Ис', 'Иер', 'Плач', 'Иез', 'Дан', 'Ос',
    'Иоил', 'Амос', 'Авд', 'Иона', 'Мих', 'Наум', 'Авв', 'Соф', 'Агг', 'Зах',
    'Мал', '2 Езд', 'Тов', 'Иудифь', 'Прем. Солом', 'Сир', 'Посл Иер', 'Вар',
    '1 Мак', '2 Мак', '3 Мак', '3 Езд', 'Мф', 'Мк', 'Лк', 'Ин', 'Деян', 'Иак',
    '1 Пет', '2 Пет', '1 Ин', '2 Ин', '3 Ин', 'Иуд', 'Рим', '1 Кор', '2 Кор',
    'Гал', 'Еф', 'Флп', 'Кол', '1 Сол', '2 Сол', '1 Тим', '2 Тим', 'Тит',
    'Флм', 'Евр',
  ];

  /// The Bible book id for a Russian short name (`Лк`), or 0 when unknown.
  static int bookIdFor(String shortName) {
    final i = bookShortNames.indexOf(shortName);
    return i < 0 ? 0 : i;
  }

  final Repository repo;
  GospelReading(this.repo);

  Future<GospelReadingResult> resolve(String name,
      {String translation = 'synodal'}) async {
    if (name.isEmpty) {
      return const GospelReadingResult(
          title: '', reference: '', body: 'Произошла ошибка!!!');
    }

    final dotComma = name.indexOf('.,');
    if (dotComma < 0) {
      return GospelReadingResult(title: '', reference: name, body: '');
    }
    final shortName = name.substring(0, dotComma);

    final idBible = bookIdFor(shortName);
    final bookName =
        await repo.bibleBookName(idBible, translation: translation) ?? shortName;

    final rest = name.replaceFirst('$shortName.,', '');
    final buffer = StringBuffer();
    if (rest.contains(';')) {
      for (final part in rest.split(';')) {
        buffer.write(await _parseText(idBible, part, translation));
        buffer.write('<br>');
      }
    } else {
      buffer.write(await _parseText(idBible, rest, translation));
    }

    // The reading's starting chapter — the roman numeral before the first
    // colon of the first citation — so the reader can bookmark that chapter.
    final firstCitation = rest.contains(';') ? rest.split(';').first : rest;
    final colon = firstCitation.indexOf(':');
    final startChapter =
        colon < 0 ? 0 : romanToArabic(firstCitation.substring(0, colon).trim());

    return GospelReadingResult(
        title: bookName,
        reference: name,
        body: buffer.toString(),
        bookId: idBible,
        chapterId: startChapter);
  }

  Future<String> _parseText(
      int idBible, String name, String translation) async {
    int count = 0;
    int firstColon = name.indexOf(':');
    if (firstColon != -1) count = 1;
    if (firstColon != -1) {
      final secondColon = name.indexOf(':', firstColon + 1);
      if (secondColon != -1) count = 2;
    }

    final text = StringBuffer();

    if (count == 1) {
      final end = name.indexOf(':');
      final chapterRoman = name.substring(0, end);
      final chapterId = romanToArabic(chapterRoman);
      var chapterText =
          (await repo.bibleChapterText(idBible, chapterId, translation: translation)) ?? '';
      chapterText = chapterText.replaceAll('\r\n', '<br>');

      final verses = name.replaceFirst('$chapterRoman:', '');
      void slice(String range) {
        if (range.contains('-')) {
          final m = range.split('-');
          final s = int.tryParse(m[0]) ?? 0;
          final e = int.tryParse(m[1]) ?? 0;
          _appendRange(text, chapterText, s, e + 1);
        } else {
          final s = int.tryParse(range) ?? 0;
          _appendRange(text, chapterText, s, s + 1);
        }
      }

      if (verses.contains(',')) {
        for (final part in verses.split(',')) {
          slice(part);
        }
      } else {
        slice(verses);
      }
      return text.toString().replaceAll('<p>', '$chapterId.');
    } else if (count == 2 && !name.contains(',')) {
      // Cross-chapter range: X:23-XI:20
      final start = name.indexOf(':');
      final chapterRomanStart = name.substring(0, start);
      final chapterIdStart = romanToArabic(chapterRomanStart);
      var startText = (await repo.bibleChapterText(idBible, chapterIdStart,
              translation: translation)) ??
          '';
      startText = startText.replaceAll('\r\n', '<br>');

      final end = name.indexOf(':', start + 1);
      final startDefis = _findDefis(end, name);
      final chapterRomanEnd = name.substring(startDefis + 1, end);
      final chapterIdEnd = romanToArabic(chapterRomanEnd);

      final pIdStart = int.tryParse(name.substring(start + 1, startDefis)) ?? 0;
      final s0 = startText.indexOf('<p>$pIdStart');
      if (s0 >= 0) {
        text.write(startText.substring(s0));
        text.write('<br>');
      }
      var out = text.toString().replaceAll('<p>', '$chapterIdStart.');
      text.clear();
      text.write(out);

      // Middle whole chapters.
      for (var c = chapterIdStart + 1; c < chapterIdEnd; c++) {
        var mid =
            (await repo.bibleChapterText(idBible, c, translation: translation)) ?? '';
        mid = mid.replaceAll('\r\n', '<br>').replaceAll('<p>', '$c.');
        text.write(mid);
        text.write('<br>');
      }

      var endText = (await repo.bibleChapterText(idBible, chapterIdEnd,
              translation: translation)) ??
          '';
      endText = endText.replaceAll('\r\n', '<br>');
      final pIdEnd = int.tryParse(name.substring(end + 1)) ?? 0;
      final e1 = endText.indexOf('<p>${pIdEnd + 1}');
      final endChunk =
          (e1 != -1 ? endText.substring(0, e1) : endText).replaceAll(
        '<p>',
        '$chapterIdEnd.',
      );
      text.write(endChunk);
      text.write('<br>');
      return text.toString();
    }
    return text.toString();
  }

  void _appendRange(StringBuffer text, String chapterText, int from, int toEx) {
    final start = chapterText.indexOf('<p>$from');
    if (start < 0) return;
    final end = chapterText.indexOf('<p>$toEx');
    if (end != -1) {
      text.write(chapterText.substring(start, end));
    } else {
      text.write(chapterText.substring(start));
    }
    text.write('<br>');
  }

  int _findDefis(int number, String text) {
    int startDefis = 0;
    for (var i = 0; i < 4; i++) {
      final tmp = text.indexOf('-', startDefis + 1);
      if (tmp == -1) return startDefis;
      if (tmp < number) {
        startDefis = tmp;
      } else {
        return startDefis;
      }
    }
    return 0;
  }

  static int romanToArabic(String rome) {
    const romeSyms = [
      'M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'
    ];
    const arab = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
    var s = rome.trim();
    var result = 0;
    var i = 0;
    while (i < romeSyms.length && s.isNotEmpty) {
      final sym = romeSyms[i];
      if (sym.length <= s.length && s.startsWith(sym)) {
        result += arab[i];
        s = s.substring(sym.length);
      } else {
        i++;
      }
    }
    return result;
  }
}
