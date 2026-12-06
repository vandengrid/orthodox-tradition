import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/util/commemoration.dart';

void main() {
  group('primaryCommemoration', () {
    test('empty / sentinel', () {
      expect(primaryCommemoration(''), '');
      expect(primaryCommemoration('#'), '');
    });

    test('strips tags, bullet and the great-feast sigil', () {
      const html =
          '<b><FONT COLOR=RED>• (+)</FONT> <FONT COLOR=RED>THE '
          '<a href="activity-run://x?id=1">NATIVITY</a> OF THE THEOTOKOS</FONT></b>';
      expect(primaryCommemoration(html), 'THE NATIVITY OF THE THEOTOKOS');
    });

    test('tolerates the malformed "• +)" sigil (Beheading in the source)', () {
      const html =
          '<b><FONT COLOR=RED>• +)</FONT> <FONT COLOR=RED>The '
          '<a href="activity-run://x?id=2">Beheading</a> of the Forerunner</FONT></b>';
      expect(primaryCommemoration(html), 'The Beheading of the Forerunner');
    });

    test('keeps only the first entry of a multi-line list', () {
      const html = '• Ven. <a href="x">Pimen</a> the Great (c. 450)\r\n'
          '• Ven. <a href="y">Someone</a> else';
      expect(primaryCommemoration(html), 'Ven. Pimen the Great (c. 450)');
    });

    test('decodes basic entities and collapses whitespace', () {
      expect(primaryCommemoration('•  Sts. A &amp;  B'), 'Sts. A & B');
    });
  });
}
