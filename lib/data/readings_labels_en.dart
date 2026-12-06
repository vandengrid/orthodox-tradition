/// English for the short service/rank/feast labels of the readings HTML
/// («Утр.-», «Лит. - Свт.:», «На 6-м часе:», «а на литургии – чтения дня и
/// преподобного:», «Недели по Богоявлении:» …).
///
/// The labels are built from a small closed vocabulary, so they are translated
/// by composition — a service prefix, a conjunction, a subject (rank, feast,
/// Sunday/Saturday, a ranked saint's name), an optional «(под зачало)» — over
/// hand-written tables, never by machine translation. Usage follows the same
/// ROCOR/OCA renderings as the feast names in `content_l10n.dart`.
///
/// Anything outside that vocabulary — the longer rubric notes, which can quote
/// hymnography — returns null and stays Russian (fail soft, never a guess).
class ReadingsLabelsEn {
  ReadingsLabelsEn._();

  static final _cyrillic = RegExp('[А-Яа-яЁё]');

  /// The English for one label (a text run outside the links, without its
  /// surrounding whitespace), or null when it is not a known label.
  static String? translate(String raw) {
    var s = raw
        .replaceAll('–', '-')
        .replaceAll('́', '') // stress mark, «на́вечерия»
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (!s.contains(_cyrillic)) return null;

    // Leading footnote stars («* См. Типикон…») are a marker, kept in front.
    final lead = RegExp(r'^(\*+)\s*').firstMatch(s);
    final leadStars = lead?[1] ?? '';
    if (lead != null) s = s.substring(lead.end);

    final whole = _sentences[s];
    if (whole != null) return '$leadStars$whole';
    if (leadStars.isNotEmpty) {
      final see = _typikonRef(s);
      return see == null ? null : '$leadStars $see';
    }

    // Footnote stars inside a label («Ризы** (под зачало):») move to just
    // before the final punctuation.
    final stars = RegExp(r'\*+').allMatches(s).map((m) => m[0]).join();
    s = s.replaceAll('*', '').replaceAll(RegExp(r'\s+'), ' ').trim();
    s = s.replaceAllMapped(RegExp(r'\s+([:,.])$'), (m) => m[1]!);

    var punct = '';
    if (s.endsWith(':') || s.endsWith(',') || s.endsWith('.')) {
      punct = s.substring(s.length - 1);
      s = s.substring(0, s.length - 1).trim();
    }
    // «(Недели 29-й)» — a parenthesised label.
    var open = '', close = '';
    if (s.startsWith('(') && s.endsWith(')')) {
      open = '(';
      close = ')';
      s = s.substring(1, s.length - 1).trim();
    }
    final body = _line(s);
    if (body == null) return null;
    // «Утр.-Ев. 5-е,» introduces the link on the next line: a colon in English.
    if (punct == ',' && RegExp(r'Gospel \d+$').hasMatch(body)) punct = ':';
    return '$leadStars$open$body$close$stars$punct';
  }

  /// A label without its final punctuation.
  static String? _line(String s) {
    if (s.isEmpty) return '';
    final exact = _sentences[s] ?? _withoutDot(_sentences['$s.']);
    if (exact != null) return exact;

    // Service prefix: «Утр.-…», «Лит. - …», «На веч.-…».
    final svc = RegExp(r'^(Утр|Лит|На веч)\.?\s*-\s*(.*)$').firstMatch(s);
    if (svc != null) {
      final name = _services[svc[1]]!;
      if (svc[2]!.isEmpty) return '$name:';
      final rest = _line(svc[2]!);
      return rest == null ? null : '$name — $rest';
    }
    // «На 6-м часе», «на 6-м часе поклонение Кресту».
    final hour = RegExp(r'^([Нн])а (\d+)-м часе\s*(.*)$').firstMatch(s);
    if (hour != null) {
      final at = hour[1] == 'Н' ? 'At' : 'at';
      final n = int.parse(hour[2]!);
      final head = '$at the ${_hours[n] ?? _ordinal(n)} Hour';
      if (hour[3]!.isEmpty) return head;
      final rest = _sentences[hour[3]!] ?? _line(hour[3]!);
      return rest == null ? null : '$head, $rest';
    }
    // Conjunctions.
    for (final (ru, en) in const [('и ', 'and '), ('или ', 'or '), ('а ', 'and ')]) {
      if (s.startsWith(ru)) {
        final rest = _line(s.substring(ru.length));
        return rest == null ? null : '$en$rest';
      }
    }
    // «на литургии - чтения дня и преподобного», «Евангелие - дня и святых».
    final at = RegExp(r'^на литургии ?- ?(?:чтения )?(.+)$').firstMatch(s);
    if (at != null) {
      final of = _genitives(at[1]!);
      return of == null ? null : 'at the Liturgy – the readings of $of';
    }
    final gospel = RegExp(r'^Евангелие ?- ?(.+)$').firstMatch(s);
    if (gospel != null) {
      final of = _genitives(gospel[1]!);
      return of == null ? null : 'the Gospel of $of';
    }
    // «дня, а Евангелие-святых».
    final split = s.indexOf(', а ');
    if (split > 0) {
      final a = _line(s.substring(0, split));
      final b = _line(s.substring(split + 4));
      return (a == null || b == null) ? null : '$a, and $b';
    }
    if (s == 'дня') return 'of the day';

    // Weekday clauses: «за среду», «- за понедельник и за вторник».
    final days = RegExp(r'^-?\s*за (\S+)(?: и за (\S+))?(?: \(под зачало\))?$')
        .firstMatch(s);
    if (days != null) {
      final d1 = _weekdaysAcc[days[1]], d2 = days[2] == null ? '' : _weekdaysAcc[days[2]];
      if (d1 == null || d2 == null) return null;
      final together = s.endsWith('(под зачало)') ? ' (read together)' : '';
      return 'for $d1${d2.isEmpty ? '' : ' and $d2'}$together';
    }
    // «в понедельник первыя седмицы», «в четверток пятой седмицы».
    final week = RegExp(r'^в (\S+) (первыя|пятой) седмицы$').firstMatch(s);
    if (week != null) {
      final d = _weekdaysAcc[week[1]];
      if (d == null) return null;
      return 'on $d of the ${week[2] == 'первыя' ? 'first' : 'fifth'} week';
    }

    // «Ев. 5-е», «3-я паримия», «7-е».
    final gosp = RegExp(r'^Ев\. (\d+)-е$').firstMatch(s);
    if (gosp != null) return 'Gospel ${gosp[1]}';
    final par = RegExp(r'^(\d+)-я паримия$').firstMatch(s);
    if (par != null) return 'Reading ${par[1]}';
    final nth = RegExp(r'^(\d+)-е$').firstMatch(s);
    if (nth != null) return nth[1];

    // «… (под зачало)».
    if (s.endsWith('(под зачало)')) {
      final subj = _subject(s.substring(0, s.length - '(под зачало)'.length).trim());
      return subj == null ? null : '$subj (read together)';
    }
    return _subject(s);
  }

  /// A rank, feast, Sunday/Saturday, or ranked saint («Прп. Сампсона»).
  static String? _subject(String s) {
    final cap = s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
    final known = _subjects[s] ?? _subjects[cap];
    if (known != null) return known;

    final sun = RegExp(r'^(Недели|Субботы) (пред|по) (.+)$').firstMatch(s);
    if (sun != null) {
      final feast = _feastsAfterPreposition[sun[3]];
      if (feast == null) return null;
      final day = sun[1] == 'Недели' ? 'Sunday' : 'Saturday';
      return '$day ${sun[2] == 'пред' ? 'before' : 'after'} $feast';
    }
    final nthSun = RegExp(r'^Недели (\d+)-й$').firstMatch(s);
    if (nthSun != null) {
      return '${_ordinal(int.parse(nthSun[1]!))} Sunday after Pentecost';
    }
    // «или свв.»/«Вмч. или свв.» — alternatives.
    final or = s.indexOf(' или ');
    if (or > 0) {
      final a = _subject(s.substring(0, or));
      final b = _subject(s.substring(or + 5));
      return (a == null || b == null) ? null : '$a or $b';
    }
    // Rank + name, longest rank first («Блгв. кн. Александра»).
    for (final rank in _ranksByLength) {
      for (final r in [rank, rank.toLowerCase()]) {
        if (!cap.startsWith('$r ') && !s.startsWith('$r ')) continue;
        final name = _names[s.substring(r.length + 1)];
        if (name == null) continue;
        final title = _rankTitles[rank] ?? _subjects[rank]!;
        return '$title $name';
      }
    }
    return null;
  }

  /// A list of whose readings: «дня и святителя» → «the day and of the
  /// hierarch»; «дня, за четверг (под зачало) и преподобного» → «the day, of
  /// Thursday (read together) and of the venerable».
  static String? _genitives(String s) {
    final items = s.split(RegExp(r', | и '));
    final out = <String>[];
    for (var item in items) {
      item = item.trim();
      var together = '';
      if (item.endsWith('(под зачало)')) {
        together = ' (read together)';
        item = item.substring(0, item.length - '(под зачало)'.length).trim();
      }
      final en = _genitiveItem(item);
      if (en == null) return null;
      out.add('$en$together');
    }
    if (out.length == 1) return out.single;
    return '${out.sublist(0, out.length - 1).join(', of ')} and of ${out.last}';
  }

  static String? _genitiveItem(String item) {
    if (item == 'дня') return 'the day';
    final day = RegExp(r'^за (\S+)$').firstMatch(item);
    if (day != null) return _weekdaysAcc[day[1]];
    final sat = RegExp(r'^субботы (пред|по) (.+)$').firstMatch(item);
    if (sat != null) {
      final feast = _feastsAfterPreposition[sat[2]];
      if (feast == null) return null;
      return 'the Saturday ${sat[1] == 'пред' ? 'before' : 'after'} $feast';
    }
    return _genitiveRanks[item];
  }

  static String? _typikonRef(String s) {
    final m = RegExp(r'^См\. Типикон, (\d+) (\S+?)(, Маркова глава)?\.$')
        .firstMatch(s);
    if (m == null) return null;
    final month = _monthsGen[m[2]];
    if (month == null) return null;
    return 'See the Typikon, ${m[1]} $month${m[3] == null ? '' : ', Markan Chapter'}.';
  }

  static String? _withoutDot(String? s) =>
      (s != null && s.endsWith('.')) ? s.substring(0, s.length - 1) : s;

  static String _ordinal(int n) {
    if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
    return switch (n % 10) { 1 => '${n}st', 2 => '${n}nd', 3 => '${n}rd', _ => '${n}th' };
  }

  static const _services = {'Утр': 'Matins', 'Лит': 'Liturgy', 'На веч': 'At Vespers'};

  /// The canonical Hours are spelled out, as in the rubric notes.
  static const _hours = {1: 'First', 3: 'Third', 6: 'Sixth', 9: 'Ninth'};

  /// Whole labels and short standing notes, matched exactly (normalised,
  /// footnote stars removed).
  static const _sentences = {
    'Литургия Преждеосвященных Даров.': 'Liturgy of the Presanctified Gifts.',
    'Литургия св. Иоанна Златоуста.': 'Liturgy of St John Chrysostom.',
    'Литургия св. Василия Великого.': 'Liturgy of St Basil the Great.',
    'Литургии не положено.': 'No Liturgy is appointed.',
    'Литургии не положено. Часы навечерия.':
        'No Liturgy is appointed. The Royal Hours of the eve.',
    'День постный.': 'A fast day.',
    'Строгий пост.': 'Strict fast.',
    'Поминовение усопших.': 'Commemoration of the departed.',
    'Поминовение усопших воинов.': 'Commemoration of departed soldiers.',
    'Начало Постной Триоди.': 'The Lenten Triodion begins.',
    'Заговенье на мясо.': 'Last day for meat.',
    'Заговенье на Великий пост.': 'Last day before Great Lent.',
    'Заговенье на Успенский пост.': 'Last day before the Dormition Fast.',
    'Начало Петрова поста.': 'The Apostles\' Fast begins.',
    'Начало Успенского поста.': 'The Dormition Fast begins.',
    'Начало Рождественского поста.': 'The Nativity Fast begins.',
    'Совершается малое освящение воды.': 'The Lesser Blessing of Water is served.',
    'По заамвонной молитве освящается артос.':
        'After the Prayer behind the Ambo the artos is blessed.',
    'поклонение Кресту': 'veneration of the Cross',
    'Служба только по Триоди.': 'The service is from the Triodion only.',
    'Служба ап. Кодрата поется 22 сентября.':
        'The service of the Apostle Quadratus is sung on 22 September.',
    'Службу святых отцов см. 16 июля в Минее.':
        'For the service of the Holy Fathers, see 16 July in the Menaion.',
    'На утрене поется': 'Sung at Matins:',
    'Паримии': 'Old Testament readings',
    'Паримии Богородицы из книг': 'Old Testament readings of the Theotokos, from the books',
    'На освящении воды': 'At the blessing of water',
    'На водоосвящении': 'At the blessing of water',
    'На умовении ног': 'At the washing of the feet',
    'По умовении ног': 'After the washing of the feet',
    'на утрени, по великом славословии': 'at Matins, after the Great Doxology',
    'на вечерне': 'at Vespers',
    'На веч.': 'At Vespers',
    'на веч.': 'at Vespers',
    'Понедельник': 'Monday',
    'Вторник': 'Tuesday',
    'Среда': 'Wednesday',
    'или': 'or',
    '(или': '(or',
    'Ев. составное': 'Composite Gospel',
    'Ап. составной': 'Composite Epistle',
    'За упокой': 'For the departed',
  };

  /// Ranks, feasts, and other subjects of a reading set — the label names whose
  /// readings follow («Свт.:» = the hierarch's readings).
  static const _subjects = {
    'Ряд': 'Of the day',
    'Ряд.': 'Of the day',
    'Свт.': 'Hierarch',
    'Свтт.': 'Hierarchs',
    'Прп.': 'Venerable',
    'Прпп.': 'Venerable Saints',
    'Мч.': 'Martyr',
    'Мчч.': 'Martyrs',
    'Мц.': 'Martyr',
    'Вмч.': 'Great Martyr',
    'Вмц.': 'Great Martyr',
    'Сщмч.': 'Hieromartyr',
    'Сщмчч.': 'Hieromartyrs',
    'Прмч.': 'Venerable Martyr',
    'Прмц.': 'Venerable Martyr',
    'Свв.': 'Saints',
    'Прав.': 'Righteous',
    'Ап.': 'Apostle',
    'Апп.': 'Apostles',
    'Прор.': 'Prophet',
    'Равноап.': 'Equal-to-the-Apostles',
    'Равноапп.': 'Equals-to-the-Apostles',
    'Блж.': 'Blessed',
    'Первомч.': 'Protomartyr',
    'Первомц.': 'Protomartyr',
    'Исп.': 'Confessor',
    'Блгв. кн.': 'Right-believing Prince',
    'Блгвв. кнн.': 'Right-believing Princes',
    'Прп. и мч.': 'Venerable and Martyr',
    'Свв. отцов': 'Holy Fathers',
    'Предтечи': 'Forerunner',
    'Богородицы': 'Theotokos',
    'Бессребреников': 'Unmercenaries',
    'Архангела': 'Archangel',
    'Креста': 'Cross',
    'Образа': 'Holy Image',
    'Богоотцов': 'Ancestors of God',
    'Святых Богоотцов': 'Holy Ancestors of God',
    'Обновления': 'Dedication of the Church',
    'Благовещения': 'Annunciation',
    'Страстотерпцев': 'Passion-bearers',
    'Новолетия': 'Church New Year',
    'Сретения': 'Meeting of the Lord',
    'Обрезания': 'Circumcision of the Lord',
    'Трясения': 'Earthquake',
    'Бесплотных': 'Bodiless Powers',
    'Ризы': 'Robe',
    'Великого Вторника': 'Great Tuesday',
  };

  /// How a rank reads in front of a saint's name, where that differs from the
  /// bare label («Свт. Феофана» → «St Theophan», not «Hierarch Theophan»).
  static const _rankTitles = {'Свт.': 'St', 'Свтт.': 'Sts'};

  static final _ranksByLength = (_subjects.keys
          .where((k) => k.endsWith('.') || k.contains('кн'))
          .toList()
        ..sort((a, b) => b.length.compareTo(a.length)));

  /// Saints named in the labels, genitive → English (ROCOR usage).
  static const _names = {
    'Феофана': 'Theophan',
    'Максима Грека': 'Maximus the Greek',
    'Леонтия': 'Leontius',
    'Сампсона': 'Sampson',
    'Евфросинии': 'Euphrosyne',
    'Афанасия': 'Athanasius',
    'Паисия': 'Paisius',
    'Григория': 'Gregory',
    'Варлаама': 'Barlaam',
    'Александра': 'Alexander',
    'Иоанна Русского': 'John the Russian',
    'Дионисия': 'Dionysius',
    'Харитона': 'Chariton',
    'Онуфрия и Петра': 'Onuphrius and Peter',
    'Владимира': 'Vladimir',
    'Даниила': 'Daniel',
    'Анны': 'Anna',
  };

  /// Genitive ranks after «чтения дня и …».
  static const _genitiveRanks = {
    'святителя': 'the hierarch',
    'преподобного': 'the venerable',
    'преподобных': 'the venerable saints',
    'священномученика': 'the hieromartyr',
    'Богородицы': 'the Theotokos',
    'блаженной': 'the blessed',
    'мученика': 'the martyr',
    'праведного': 'the righteous',
    'новомучеников': 'the new martyrs',
    'святых': 'the saints',
    'блгв. кн. Даниила': 'Right-believing Prince Daniel',
    'преподобной': 'the venerable',
    'преподобномученицы': 'the venerable martyr',
    'великомученика': 'the great martyr',
    'великомученика Феодора': 'Great Martyr Theodore',
    'равноапостольного': 'the Equal-to-the-Apostles',
    'равноапостольной': 'the Equal-to-the-Apostles',
    'благоверного князя': 'the right-believing prince',
    'блгв. царевича': 'the right-believing tsarevich',
    'Всех преподобных отцов Афонских': 'All Venerable Fathers of Athos',
    'Отцов Поместного Собора': 'the Fathers of the Local Council',
  };

  static const _feastsAfterPreposition = {
    'Рождеством Христовым': 'the Nativity of Christ',
    'Рождестве Христовом': 'the Nativity of Christ',
    'Богоявлением': 'Theophany',
    'Богоявлении': 'Theophany',
    'Воздвижением': 'the Exaltation of the Cross',
    'Воздвижении': 'the Exaltation of the Cross',
  };

  static const _weekdaysAcc = {
    'понедельник': 'Monday',
    'вторник': 'Tuesday',
    'среду': 'Wednesday',
    'четверг': 'Thursday',
    'четверток': 'Thursday',
    'пятницу': 'Friday',
    'субботу': 'Saturday',
  };

  static const _monthsGen = {
    'января': 'January', 'февраля': 'February', 'марта': 'March',
    'апреля': 'April', 'мая': 'May', 'июня': 'June', 'июля': 'July',
    'августа': 'August', 'сентября': 'September', 'октября': 'October',
    'ноября': 'November', 'декабря': 'December',
  };
}
