# English translation guide

How the reference content (saints' lives, icon histories, articles) is put into English, so that
thousands of entries, translated in many sittings, read as one book. Read the shared rules in
[README.md](README.md) first; this file adds what is particular to English.

The guide was drawn up from a sweep of the September lives (408 entries, about 1.6 million
characters) and the English calendar the app already ships. Extend it when a new month brings a term
it does not cover, and add the term to the glossary below, so the next translator makes the same
choice.

## 1. Register and spelling

- **Church prose of the English-speaking Russian Church.** Clear, dignified, modern English, the
  register of ROCOR's and the OCA's own lives in English. Not archaic, not journalistic, never
  chatty.
- **American spelling and punctuation** (honor, center, baptized, traveled), double quotation marks
  “ ” with single ‘ ’ inside, the serial comma, an em dash — with spaces — for the Russian dash in a
  sentence, an en dash for ranges (1918–1920, Matt. 9:20–22).
- Russian guillemets «» become “ ”. Russian ellipsis … stays as …
- Names of icons take curly double quotes: the “Tenderness” Icon, The “Unburnt Bush” Icon of the
  Mother of God (the calendar's straight single quotes are not copied; `check` ignores quote style
  when comparing a title with the calendar).
- **Pronouns for God** (He, His, Him, Thee, Thy) are capitalized where the Russian capitalizes them.
  The Mother of God's pronouns follow the Russian too (She, Her when the Russian writes Она, Ее).
- **Dialogue.** Russian dash-dialogue (“— Нет, — ответил он.”) becomes English quotation marks:
  “No,” he answered. One Russian line stays one English line.
- **Translator insertions** go in square brackets and are allowed only for (a) a word the Russian
  plainly lacks (Ryazan [Province]), (b) a conjecture where the Russian is garbled, and (c) a pun that
  cannot be carried into English, glossed in a few words. Translate a pun instead wherever its sense
  survives. Each insertion is listed in the batch notes. No other explanation is ever added.
- **Direct speech** is modern English (“you”). **Words addressed to God, the Mother of God or a saint
  in prayer** use Thee/Thou (“Most Holy Theotokos, save us”; “Lord, receive my spirit”). Scripture
  keeps its edition's own wording (section 6).

## 2. Names of saints

1. **The calendar decides spellings, the Russian decides facts.** When the Russian title and the calendar disagree on a *rank* or a
   *date*, the life follows its own Russian text (it is a translation of that text) and the
   difference goes into the batch notes; only the *spelling of names* is taken from the calendar.
   Every work file carries the English line the calendar already shows for
   that saint (the `en_link`/`calendar` line). The life's title and every mention of that saint use
   exactly that name. Never re-spell a name the calendar has fixed.
2. Otherwise, **ROCOR usage first, then OCA.** For a saint the calendar does not name, use the form
   ROCOR uses in English (the Jordanville calendar, synod.com); where ROCOR has no form, the OCA's.
3. **Given names of saints, clergy and monastics, and of laypeople in church contexts, take their
   English church form**, whatever spelling the Russian uses: Николай → Nicholas, Василий → Basil,
   Алексий/Алексей → Alexis, Сергий/Сергей → Sergius, Феодор/Фёдор → Theodore, Димитрий/Дмитрий →
   Demetrius, Георгий/Егор → George, Иоанн/Иван → John, Пётр → Peter, Михаил → Michael, Григорий →
   Gregory, Андрей → Andrew, Павел → Paul, Иаков → James (Jacob only for the Patriarch), Евгений →
   Eugene, Константин → Constantine, Игнатий → Ignatius, Гермоген → Hermogenes, Тихон → Tikhon,
   Серафим → Seraphim, Макарий → Macarius, Мария → Mary (Maria in a new martyr's name when the
   calendar writes Maria), Екатерина → Catherine, Евдокия → Eudocia, Параскева → Paraskeva, Ирина →
   Irina, Наталия → Natalia, Софья/София → Sophia, Анна → Anna, Елизавета → Elizabeth.
4. **Patronymics and surnames are transliterated** (section 4): Георгий Ефремович Долганов → George
   Efremovich Dolganov.
5. **People outside the Church's life** (Soviet officials, investigators, revolutionaries) keep
   transliterated given names: Яков Юровский → Yakov Yurovsky. Rulers and figures with an established
   English name keep it: Peter the Great, Catherine II, Ivan the Terrible, Lenin, Stalin.
6. **Батюшка, отец, о.** In narration a priest is **Father <name>** (or “the priest” where the
   Russian is generic), never “the father”, which reads as a parent. In speech and as the people's
   name for a priest or elder, **Batiushka** (capitalized, like a name). отец Петр / о. Петр →
   Father Peter; never “Fr.”. Матушка (a priest's wife, an abbess) → Matushka, likewise.
7. **Patronymics from Александр** keep the established x (Alexandrovich, Alexandrovna); everything
   else follows the table (Alekseevich, Alekseev). Русь → **Rus** (no apostrophe) for the
   medieval land; Россия, and Русь where the Russian means the country of modern times, → Russia; a Patriarch of
   Moscow is “of Moscow and All Russia” unless the calendar names that saint otherwise. Sees in a
   title are in the Russian title's order.
8. **Monastic names.** “в миру Георгий” → “in the world George”; “пострижен с именем Гермоген” →
   “tonsured with the name Hermogenes”; “в крещении наречен Иоанном” → “named John at baptism”.

## 3. Ranks of sanctity, and the title line

The title line (the `<b>` line, and `name` in the header) follows the calendar's pattern:
**rank + name + (surname) + , + office**.

| Russian | English |
| --- | --- |
| Священномученик / -ца | Hieromartyr |
| Преподобномученик | Venerable Martyr |
| Преподобномученица | Venerable Martyr (Venerable Woman Martyr only where that saint's calendar line writes it) |
| Мученик | Martyr |
| Мученица | Martyr (Woman Martyr only where the calendar writes it) |
| Преподобный священномученик | Venerable Hieromartyr |
| Великомученик / -ца | Greatmartyr |
| Преподобный / -ая | Venerable (Ven. in the calendar; spelled out in a life) |
| Святитель | St. (title line); “the holy hierarch” or “the saint” in running text |
| Священноисповедник | Hieroconfessor |
| Преподобноисповедник / -ца | Venerable Confessor |
| Исповедник / -ца | Confessor |
| Равноапостольный / -ая | Equal-to-the-Apostles |
| Благоверный князь / княгиня | Right-believing Prince / Princess |
| Страстотерпец | Passion-bearer |
| Блаженный / -ая | Blessed |
| Праведный / -ая | Righteous |
| Бессребреник | Unmercenary |
| Юродивый (Христа ради) | Fool-for-Christ |
| Апостол от 70-ти | Apostle of the Seventy |
| пресвитер (in a title) | Priest (as the calendar writes it); presbyter in the text of an early-Church life |
| Пророк | Prophet |
| Первомученик | Protomartyr |
| Новомученики и исповедники Церкви Русской | the New Martyrs and Confessors of the Russian Church |
| Святой (before a name, in text) | St. |

Category headings (`name_title`) are filled by the build from
`tool/content_l10n/categories.json`; translators do not write them.

## 4. Transliteration (surnames, patronymics, places without an English form)

A simplified BGN/PCGN, the system the calendar's surnames already use (Kiselev, Chernyshev,
Selivestrova):

| а a | б b | в v | г g | д d | е e | ё e | ж zh | з z | и i | й y |
| к k | л l | м m | н n | о o | п p | р r | с s | т t | у u | ф f |
| х kh | ц ts | ч ch | ш sh | щ shch | ъ — | ы y | ь — | э e | ю yu | я ya |

- Endings: -ий / -ый → **-y** (Spassky, Dmitrievsky); -ая → -aya; -ия → -ia (Natalia, Maria).
- **е is always e**, also at the start of a word and after a vowel: Efimov, Egorov, Elets, Spasskoe,
  Murzinskoe, Bolshie, Alekseevich, Nikolaevna. (The calendar's majority usage.)
- **ь or ъ before е inside a word → i**: Vasilievich, Yurievich, Grigorievich, Afanasievna, Yuriev,
  Makariev, Vlasievo. **A word ending in -ье → -ye**: Podlesye, Zaozerye, Semirechye, Ustye.
  ь before и, ю, я → y: Ilyinsky, Ilya. Otherwise ь and ъ are dropped. No apostrophes.
- **Names the calendar or an established English form already spells win**, even where the table
  would differ: Diveyevo, Yelets, Yelnat, Verkhoturye, Vesyegonsk, Medvezhyegorsk, Yezhov, Poteminsky, Svyatogorsk, Mozhaysk, Zaraysk, Yekaterinburg, Lodeynoye Pole, Velikiye Luki, Orekhovo-Zuyevo, Sourozh, Trimythous, Tikhon (Bellavin), Sabbas the Sanctified (the calendar was unified on these forms on 2026-12-18 and 12-19) (the calendar
  was unified on this form on 2026-12-18).
- **Non-Russian names** (Serbian, Romanian, Polish, Czech, Georgian) keep their own Latin spelling,
  with its diacritics when the calendar uses them: Zimonjić, Rajić, Peć, Iași, Sázava, Nowy Sacz.

## 5. Places

- **Established English names first:** Moscow, St. Petersburg, Kiev, Kazan, Nizhny Novgorod,
  Arkhangelsk (the calendar's form; never "Archangel" for the city), Tiflis (the name in use at the time), Constantinople, Jerusalem, Athos, Sinai.
  Cities renamed in Soviet times keep the name the Russian uses for that moment; do not modernize.
- **ROCOR's spellings:** Kiev (never Kyiv), Pochaev, Valaam, Solovki, Sarov, Optina, Diveyevo.
- **Monasteries:** Kiev Caves Lavra; the Near / Far Caves; Trinity-Sergius Lavra; Optina Hermitage;
  Sarov Hermitage; Solovki Monastery; Valaam Monastery; Pochaev Lavra; Diveyevo Convent.
  обитель → monastery (convent for women), лавра → Lavra, пустынь → Hermitage (in a name) or
  hermitage, скит → skete.
- **Administrative units of the Empire:** губерния → Province (Ryazan Province), уезд → District
  (Skopin District), волость → volost (Osheva volost), село → village, деревня → hamlet when the
  Russian contrasts it with село, otherwise village. Soviet units: область → Region, район →
  district, край → Territory.
- A diocese is named by its see: Херсонская епархия → the Diocese of Kherson; епископ Вольский,
  викарий Саратовской епархии → Bishop of Volsk, Vicar of the Diocese of Saratov.

## 6. Scripture

- Quote Scripture **from the app's own English Bible, verbatim**: the Old Testament from Brenton's
  Septuagint, the New Testament from the King James Version (the `brenton_kjv` text, tables
  `bible_bk` / `bible_book_bk`). Look a verse up with
  `python tool/content_l10n/content_l10n.py verse "Matthew" 16:6`.
- **One exception.** Where the Russian quotes the Synodal text at a place where it follows the
  Hebrew against the Septuagint, and the life's point rests on that reading (Job 19:25–27, "my
  redeemer liveth"), quote the King James Version for that passage, cite it as
  `(Job 19:25–27, KJV)`, and list it in the batch notes. Everywhere else the Old Testament is Brenton.
- Keep the **Russian reference numbers** (they are the Septuagint numbering, which Brenton shares):
  Пс. 50 → Ps. 50, 1 Цар. → 1 Kingdoms. **When you quote the edition, cite the verse the quoted words
  have in the edition**, so a reader who opens the app's Bible finds them: where the Russian's verse
  number differs from Brenton's or the KJV's (Ps. 114:6 → Ps. 114:7) or names the wrong verse
  (Rev. 2:26 for “faithful unto death”, Rev. 2:10), cite the edition's and say so in the notes.
- If the Russian paraphrases or quotes loosely, translate the paraphrase in plain English and keep the
  reference; quote an edition only when the Russian quotes.
- Reference style: `(Matt. 16:6)`, `(Luke 10:1)`, `(Ps. 53:6)`, `(Acts 2:11)`, `(1 Kgdms. 4:22)`,
  `(Rev. 7:14–15)`; the Russian `16, 6` becomes `16:6`.
- Abbreviations: Gen., Ex., Lev., Num., Deut., Josh., Judg., Ruth, 1–4 Kgdms., 1–2 Chron., Ezra,
  Neh., Esth., Job, Ps., Prov., Eccl., Song, Isa., Jer., Lam., Ezek., Dan., Hos., Joel, Amos, Obad.,
  Jon., Mic., Nah., Hab., Zeph., Hag., Zech., Mal., Tob., Jdt., Wis., Sir., Bar., 1–3 Macc.;
  2 Esd. (the Slavonic 3 Ezra), Matt., Mark, Luke, John, Acts, Jas., 1–2 Pet., 1–3 John, Jude, Rom., 1–2 Cor., Gal., Eph., Phil.,
  Col., 1–2 Thess., 1–2 Tim., Titus, Philem., Heb., Rev.

## 7. Dates, numbers, eras

- Dates: **April 25, 1858**; month and day: April 25. Keep every date exactly as the Russian gives it.
- **Old Style / New Style**: “по старому стилю” → “(Old Style)”, “по новому стилю” → “(New Style)”,
  “ст. ст.” → “O.S.”, “н. ст.” → “N.S.”. Do not convert dates between styles.
- † before a date of repose stays: (†1326), († December 21, 1326).
- Centuries: “в X веке” → “in the 10th century”; “до Рождества Христова” → “before the Nativity of
  Christ” (BC is not used); “от Рождества Христова” in a year → “AD” only if the Russian writes it.
- Numbers one to ten in words in running text; digits for larger numbers, **ages** (at the age of 10,
  the 18-year-old), years, dates and **terms of sentence** (sentenced to 5 years).
- **Clock time.** «в девятом часу утра» is “between eight and nine in the morning”, never “the ninth
  hour” (that is a liturgical hour); «в 4 часа вечера» is “at 4 in the afternoon”.

## 8. Church terms (glossary)

| Russian | English |
| --- | --- |
| Бог, Господь | God, the Lord |
| Христос, Спаситель | Christ, the Savior |
| Богородица; Божия Матерь; Пресвятая Богородица | the Theotokos; the Mother of God; the Most Holy Theotokos |
| Царица Небесная; Владычица | the Queen of Heaven; the Lady |
| икона Божией Матери «Знамение» | the “Sign” Icon of the Mother of God (as the calendar names it) |
| образ (an icon) | icon; image when the Russian contrasts образ and икона |
| мощи; честные останки | relics; venerable remains |
| обретение / перенесение мощей | uncovering / translation of the relics |
| прославление; причислен к лику святых | glorification; numbered among the saints |
| Собор (of saints) | Synaxis |
| Поместный / Архиерейский Собор | Local Council / Council of Bishops |
| Юбилейный Архиерейский Собор 2000 г. | the Jubilee Council of Bishops of 2000 |
| собор (a church) | cathedral |
| Святейший Синод | the Holy Synod |
| Патриарх; Местоблюститель | Patriarch; Locum Tenens |
| митрополит; архиепископ; епископ; викарий | metropolitan; archbishop; bishop; vicar bishop |
| Владыка (of a bishop) | Vladyka |
| архиерей | hierarch |
| хиротония; хиротонисан во епископа | consecration; consecrated bishop |
| рукоположен во диакона / иерея | ordained deacon / priest |
| архимандрит; игумен; игумения | archimandrite; abbot; abbess |
| иеромонах; иеродиакон | hieromonk; hierodeacon |
| протоиерей; иерей, священник | archpriest; priest |
| протодиакон; диакон | protodeacon; deacon |
| схимонах / схимонахиня; схима | schemamonk / schemanun; the schema |
| монах / монахиня | monk / nun |
| инок / инокиня | rasophore monk / nun (monk / nun when the Russian means monastic in general) |
| послушник / послушница | novice |
| пострижен в монашество / в мантию | tonsured a monk / tonsured into the mantle |
| настоятель (храма); настоятель (монастыря) | rector; superior |
| благочинный | dean |
| псаломщик | reader |
| церковный староста | churchwarden |
| духовник; старец | spiritual father; elder |
| затвор; затворник | seclusion; recluse |
| чудотворец | wonderworker |
| Божественная литургия; всенощное бдение | the Divine Liturgy; the All-Night Vigil |
| молебен; панихида; акафист | moleben; panikhida; akathist |
| тропарь; кондак | troparion; kontakion |
| причастие, Святые Таины | Communion, the Holy Mysteries |
| духовная семинария; духовная академия | theological seminary; theological academy |
| духовное училище; церковноприходская школа | church school; parish school |
| обновленцы; обновленческий раскол | Renovationists; the Renovationist schism |
| иосифляне | Josephites |
| безбожники | the godless |
| поп (the Soviet pejorative) | pop — never “pope”, which means the Pope of Rome |
| жид, жиды (the pejorative) | Yid, Yids |
| Архистратиг Михаил | the Archistrategos Michael |
| Требник, Потребник | Book of Needs |
| Типикон; Патерик | Typikon; Paterikon |
| крестный ход | procession with the cross |
| канонизирован | canonized |
| Гроб Господень | the Sepulcher of the Lord |
| погребен в безвестной (общей) могиле | buried in an unmarked (common) grave |
| в схиме Алексий | in the schema Alexis |
| советская власть | Soviet power (Soviet is capitalized, in quoted documents too) |
| месяцеслов | menologion |
| магометанство; магометанин | Islam; Muslim (never “Mohammedanism”) |
| храм Воскресения Словущего | the Church of the Resurrection (“Slovushchee”) |
| правила (Соборов) | canons |
| император (before a name) | the emperor Constantine (lowercase) |
| обитель | monastery (never “abode”) |

**Pejoratives only where someone else speaks.** поп and жид are rendered as the insults they are
(pop, Yid) **only inside historical quotations, and only where the speaker means it as an insult**: documents, testimony, letters, reported speech of
the persecutors, so the reader hears who is speaking. A fond or ordinary use (villagers saying of a
pious boy «этот будет попом») is "priest". In the author's own voice they would be
"priest" and "Jew"; in the September–December lives every occurrence is a quotation. Names and
historical terms built on the root are not pejoratives: the Judaizers (ересь жидовствующих), the
Slavonic «Жидове» (the Jews), the surnames Жидко, Жидята, the place name Жидулино.

## 9. The Soviet years

| Russian | English |
| --- | --- |
| ЧК, ВЧК; ГПУ; ОГПУ; НКВД; МГБ | Cheka; GPU; OGPU; NKVD; MGB |
| тройка НКВД | an NKVD troika |
| Особое совещание | the Special Council |
| арестован; задержан | arrested; detained |
| допрос; следователь; обвинен в… | interrogation; investigator; charged with… |
| контрреволюционная агитация (ст. 58-10 УК РСФСР) | counter-revolutionary agitation (Article 58-10 of the Criminal Code of the RSFSR) |
| приговорен к расстрелу; расстрелян | sentenced to be shot; shot |
| ссылка; выслан | exile; exiled |
| исправительно-трудовой лагерь (ИТЛ) | corrective labor camp |
| лагерь; тюрьма | camp; prison |
| Бутовский полигон | the Butovo firing range |
| реабилитирован | rehabilitated |
| УНКВД, УНКВД по … области | NKVD Directorate, the NKVD Directorate for the … Region |
| сельсовет; председатель сельсовета | village soviet; chairman of the village soviet |
| милиция | police |
| уполномоченный (ОГПУ, НКВД) | plenipotentiary |
| к/р, а/с (in quoted documents) | counter-revolutionary, anti-Soviet (spelled out) |
| большевики; красноармейцы | the Bolsheviks; Red Army soldiers |
| раскулачен; кулак | dekulakized; kulak |
| лишенец | disenfranchised person |

## 10. Pious formulas

| Russian | English |
| --- | --- |
| блаженной памяти | of blessed memory |
| приснопамятный | ever-memorable |
| отошел ко Господу; почил | reposed in the Lord; reposed (never “departed to the Lord”) |
| мирно скончался | reposed peacefully |
| преставился | reposed |
| принял мученическую кончину | received a martyr's death |
| молитвами … помилуй нас | through the prayers of … have mercy on us |
| святой; святая | St.; the saint |
| угодник Божий | God-pleaser |
| подвижник; подвиг | ascetic; struggle (ascetic feat when the Russian means a deed) |
| Царство Небесное | the Kingdom of Heaven |

## 11. Forbidden forms

`check` rejects these; they are listed in `tool/content_l10n/glossary_en.json`:

- Kyiv (Kiev), Kievo-Pechersk / Pechersk Lavra (Kiev Caves Lavra), Great Martyr / Great-martyr
  (Greatmartyr), Equal to the Apostles without hyphens, Passion bearer (Passion-bearer),
  Hegumen / hegumen (abbot), Saint Petersburg (St. Petersburg), Blessed Virgin Mary / Our Lady
  (the Mother of God, the Theotokos; "the Most Blessed Virgin Mary" is fine — it is Orthodox usage),
  BC / B.C. (before the Nativity of Christ).

It warns (a person may still need the form) on secular given-name forms that usually mean a missed
church form: Alexei, Alexey, Fyodor, Dmitry, Dmitri, Sergei, Sergey, Vasily, Nikolai, Mikhail,
Pyotr, Ioann, Georgy, Grigory. Each warning needs a look: correct for a Soviet official, wrong for a
saint.

## 12. Before handing in a batch

1. `python tool/content_l10n/content_l10n.py check --lang en` passes with no errors, and every warning
   has been looked at.
2. Every life was read through once against the Russian, sentence by sentence.
3. `NOTES.md` for the batch lists: contradictions in the Russian; every hymn or prayer translated
   inside a life; any name you could not find in the calendar, ROCOR or OCA, with the form you chose.
