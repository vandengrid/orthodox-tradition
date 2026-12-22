/// Attribution for a piece of bundled content — where the text came from and its
/// licence. Shown in the reader's info panel.
class ContentSource {
  final String name;
  final String url;
  final String license;
  final String licenseUrl;

  /// An editorial note when the bundled text was modified from its source — e.g.
  /// the English services whose 1897 imperial commemorations were replaced with
  /// modern-neutral wording. Empty when the text is reproduced verbatim.
  final String note;

  const ContentSource({
    required this.name,
    required this.url,
    required this.license,
    required this.licenseUrl,
    this.note = '',
  });
}

/// The upstream app all the bundled data is ported from — the calendar, prayers,
/// Bible and saints all originate here (see CLAUDE.md / THIRD-PARTY-LICENSES.txt).
const upstreamSource = ContentSource(
  name: '«Православный календарь» — Oleksandr Kotyuk',
  url: 'https://github.com/AlexandrKozlovskiy/OrthodoxCalendar',
  license: 'Apache License 2.0',
  licenseUrl: 'https://www.apache.org/licenses/LICENSE-2.0',
);

/// The source of a Bible translation, for the reader's info panel. The English
/// `brenton_kjv` option is Brenton's Septuagint with the KJV New Testament
/// (both public domain, ebible.org), its note disclosing the arrangement onto
/// the Synodal books. The `web` option is the public-domain World English Bible (ebible.org); the note
/// discloses the editorial arrangement — the books are ordered and the Psalms
/// numbered to follow the Russian Synodal (Orthodox) text — so the reader has
/// the full disclosure without any note in the chapter body. Any other
/// translation is the Russian Synodal text carried by the upstream app.
ContentSource bibleSource(String translation) {
  if (translation == 'brenton_kjv') {
    return const ContentSource(
      name: 'Old Testament: The Septuagint Version of the Old Testament, '
          'translated by Sir Lancelot Charles Lee Brenton (London: Samuel '
          'Bagster & Sons, 1844), with the Apocrypha of his 1851 edition. New '
          'Testament: the King James (Authorized) Version, 1611, in the '
          'standard text of 1769.',
      url: 'https://ebible.org/eng-Brenton/',
      license: 'Public domain',
      licenseUrl: 'https://ebible.org/eng-kjv/',
      note: 'The Old Testament is Brenton\'s English translation of the Greek '
          'Septuagint, the Old Testament read by the Orthodox Church. The books '
          'his 1851 edition adds as the Apocrypha — Tobit, Judith, the Wisdom of '
          'Solomon, Sirach, Baruch, 1 and 2 Maccabees, 1 Esdras, Susanna and '
          'Bel — are printed there in the King James Version\'s text, and so '
          'they are here. 2 Esdras, which the Septuagint lacks, is from the '
          'King James Apocrypha too, and the New Testament is the King James '
          'Version. All of it is in the public domain; the digital texts are '
          'from eBible.org (eng-Brenton and eng-kjv). The King James text — the '
          'New Testament and the books named above — is public domain '
          'everywhere except the United Kingdom, where the Crown holds '
          'perpetual rights to it.\n\n'
          'Brenton\'s text is kept as he wrote it, arranged to follow the '
          'Russian Synodal Bible book for book and chapter for chapter. The '
          'books are in the Slavonic order; Brenton\'s Esdras B is given as '
          'Ezra (its chapters 1–10) and Nehemiah (11–23); Susanna and Bel are '
          'Daniel 13 and 14; the Prayer of Manasseh, which the Synodal prints '
          'at the end of 2 Chronicles, follows 2 Chronicles, and 4 Maccabees, '
          'which the Synodal does not carry, follows 3 Maccabees, as in the '
          'Greek Bible. Proverbs 30 and 31:1–9, which the Septuagint places '
          'within chapter 24, are given at their Synodal places (the '
          'Septuagint-only sayings stay in chapter 24, as verses 22a–22e). '
          'Joel 2:28–32 is the Septuagint\'s Joel 3:1–5, and Joel 3 its Joel 4. '
          'Malachi 4 is the Septuagint\'s Malachi 3:19–24, with "Remember the '
          'law of Moses", which the Septuagint places last, as verse 4. 3 Kingdoms '
          '20 and 21 are in the Synodal order. Where the Septuagint begins a '
          'chapter a few verses earlier or later than the Synodal, the verses '
          'are re-divided to the Synodal chapters (Genesis 31–32, Exodus 7–8 '
          'and 21–22, Leviticus 5–6, Numbers 12–13 and 16–17, Deuteronomy '
          '12–13 and 22–23, Joshua 5–6, 1 Kingdoms 20–21, 2 Kingdoms 18–19, '
          '4 Kingdoms 11–12, 1 Chronicles 5–6, 2 Chronicles 1–2 and 13–14, '
          'Nehemiah 9–10, Job 39–40, Isaiah 8–9, Jeremiah 8–9, Ezekiel 20–21, '
          'Daniel 3–4 and 5–6, Hosea 1–2 and 11–12, Micah 4–5, Nahum 1–2, '
          'Zechariah 1–2). Nehemiah 4:1–5 is the Septuagint\'s 3:33–37 and its '
          '4:7–23 the Septuagint\'s 4:1–17 (the Septuagint has no Nehemiah '
          '4:6); Isaiah 64:1 is the second half of the Septuagint\'s 63:19, so '
          'its 64:2–12 are the Septuagint\'s 64:1–11. In the King James New '
          'Testament the closing doxology of Romans (its 16:25–27) is given as '
          'Romans 14:24–26, where the Synodal has it.\n\n'
          'Elsewhere the Septuagint\'s own arrangement remains: Exodus 35–40, '
          'Jeremiah 25–51 and Sirach 30–36 are in the Septuagint order; in '
          '3 Kingdoms 4–5 the Septuagint gives the Synodal 4:20–21 and 4:25–26 '
          'among its 2:46a–l, and the Synodal 4:22–24 and 4:27–34 (in the order '
          '4:27–28, 22–24, 29–34) as its 5:1–14, so its 5:15–32 are the Synodal '
          '5:1–18; 3 Maccabees keeps its own verse numbers; verse divisions '
          'within a chapter are the translators\' own; and passages found only '
          'in the Septuagint, or only in the Synodal, are as they are. The '
          'prologue of Sirach is numbered "Prologue 1–8". Words in italics '
          'were supplied by the translators. Square brackets are the editors\' '
          'marks: in books translated from the Hebrew they enclose words not '
          'found in the Hebrew, and in the books that have no Hebrew original '
          '(Wisdom, Sirach, Baruch, the Letter of Jeremiah, the Maccabees) words '
          'supplied in translation.',
    );
  }
  if (translation == 'web') {
    return const ContentSource(
      name: 'World English Bible (with Deuterocanon)',
      url: 'https://ebible.org/eng-web/',
      license: 'Public domain',
      licenseUrl: 'https://worldenglish.bible/',
      note: 'The World English Bible is public domain (ebible.org). It is shown '
          'here with the Orthodox canon and arranged to follow the Russian '
          'Synodal Bible, so the two translations line up book for book. The '
          'books are in the Slavonic order (the Catholic Epistles before the '
          'Epistles of St Paul), the Letter of Jeremiah is a separate book, and '
          'the Prayer of Manasseh follows 2 Chronicles (the Synodal prints it at '
          'the end of 2 Chronicles) and 4 Maccabees follows 3 Maccabees, as in '
          'the Greek Bible. '
          'The Psalms follow the Septuagint numbering used by the Orthodox Church '
          '(so the Miserere is Psalm 50, matching the Synodal); four Septuagint '
          'psalms join or split their Masoretic counterparts (for example Psalm 9 '
          'combines the Masoretic Psalms 9 and 10). The rest of the Old Testament '
          'keeps the translation\'s own chapter numbering.',
    );
  }
  return upstreamSource;
}

/// The source of a prayer: its own provenance if the row carries one (the English
/// Hapgood rows do, via [src_name]/[src_url]/[src_license]/[src_license_url] in
/// [NamedRow.raw]), otherwise the upstream app that everything else comes from.
ContentSource prayerSource(Map<String, Object?> raw) {
  final name = raw['src_name'];
  if (name is String && name.isNotEmpty) {
    return ContentSource(
      name: name,
      url: (raw['src_url'] as String?) ?? '',
      license: (raw['src_license'] as String?) ?? '',
      licenseUrl: (raw['src_license_url'] as String?) ?? '',
      note: (raw['src_note'] as String?) ?? '',
    );
  }
  return upstreamSource;
}

/// The source of a saint's life / icon history: a translated row carries its own
/// provenance (`src_*`, the same keys as a prayer row). The Russian original is
/// credited to the site it was published on (the host of its `link_source`
/// address), and its licence line names the upstream app it was bundled from.
/// A validated correction of the Russian source (`correction_note`, in the
/// reader's language) is appended to the editorial note.
ContentSource descriptionSource(Map<String, Object?> raw) {
  final base = _descriptionSource(raw);
  final correction = raw['correction_note'];
  if (correction is! String || correction.isEmpty) return base;
  return ContentSource(
    name: base.name,
    url: base.url,
    license: base.license,
    licenseUrl: base.licenseUrl,
    note: base.note.isEmpty ? correction : '${base.note}\n\n$correction',
  );
}

ContentSource _descriptionSource(Map<String, Object?> raw) {
  final name = raw['src_name'];
  if (name is String && name.isNotEmpty) return prayerSource(raw);
  final line = (raw['link_source'] as String?) ?? '';
  final url = RegExp(r'https?://\S+').firstMatch(line)?.group(0) ?? '';
  final host = (Uri.tryParse(url)?.host ?? '').replaceFirst(RegExp(r'^www\.'), '');
  if (host.isEmpty) return upstreamSource;
  return ContentSource(
    name: host,
    url: url,
    license: '${upstreamSource.license} (via ${upstreamSource.name})',
    licenseUrl: upstreamSource.licenseUrl,
  );
}
