# tool/lectionary — the readings engine's model

The database stores the daily Scripture readings (`gr2022` … `gr2026`) only for
the years upstream published. For any other year the app computes them with
`lib/calendar/readings_engine.dart`, which needs tables learned from the stored
years. This folder holds the reference model that learns those tables and the
exporter that writes them.

| File | What it does |
|---|---|
| `model.py` | Parses each stored day into blocks, learns the layers, and predicts any day by the Typikon rules. Run on its own, it scores itself leave-one-year-out. |
| `export.py` | Trains on every stored year and writes `assets/db/lectionary.json.gz` (the shipped tables) and `test/fixtures/readings_engine_fixture.json.gz` (the model's own output for 2027–2034). |

```sh
python -I tool/lectionary/model.py  <inflated calendar.db>   # scores
python -I tool/lectionary/export.py <inflated calendar.db>   # rebuild, from the repo root
```

## The layers

A stored day is a list of blocks separated by blank lines. Each block belongs to
one layer:

- **The cycle reading.**
  - The Triodion and the Pentecostarion are keyed by the offset from Pascha.
  - After Pentecost the Epistle follows the week count (All Saints week = 1) and the Gospel follows the Lukan count. The Lukan jump comes on the Monday after the Sunday after the Exaltation.
  - After Theophany the weeks are counted back from the Publican: 33, 32, 31, 30 …. In a winter of five or more weeks, the 17th week (the Canaanite woman) is inserted before the 32nd.
- **The Sunday matins Gospel**, the 11-week resurrection cycle, counted from All Saints and running until Palm Sunday.
- **The Menaion.** These are the fixed-date saints' readings and notes, taken from the best stored year for that date: an ordinary-season weekday where possible, or a Sunday for a Sunday.
- **Date-window commemorations.** These are the Saturdays and Sundays before and after the Nativity, Theophany and the Exaltation, the Forefathers, and the Fathers of the Councils.
- **Displacement.** A feast whose own Liturgy readings replace the cycle reading moves that reading "под зачало" to the day before. It goes to the day after when the day before is a Sunday or another feast.

## Accuracy

Held out a year at a time and trained on the other four, the model reproduces about 77% of stored days exactly and 92–93% of their citations. No day comes out empty. Most of the remaining misses are year-specific editorial notes ("* Если совершается…") and rare collisions of feasts.

In the app the tables are learned from all five years. `test/readings_engine_test.dart` checks three things:

- the Dart port matches this model day for day;
- no day from 2027 to 2099 is left without readings;
- the in-sample agreement with the stored years stays above its floor.

The Paschalion used here is valid for 1900–2099.
