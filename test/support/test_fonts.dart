import 'dart:io';

import 'package:flutter/services.dart';

/// Registers the fonts a rendered screenshot needs.
///
/// Without them every glyph rasterises as an empty box, so a golden would say
/// nothing about text colour or layout. Both faces are taken from the Flutter
/// SDK's own cache, located by walking up from the executable running the test —
/// derived rather than hardcoded, because the depth differs by runner (`flutter
/// test` runs inside `flutter_tester.exe`, not `dart.exe`) and the SDK root moves
/// with whichever version `fvm` selected.
class TestFonts {
  /// Absolute path of each family that was registered, keyed by family name.
  ///
  /// Callers assert on the *source*, not merely on success: falling back to a
  /// different face would silently change glyph metrics and rebaseline every
  /// golden.
  static final Map<String, String> loaded = {};

  static bool _done = false;

  static Future<void> register() async {
    if (_done) return;
    _done = true;

    final dir = _sdkFontDir();
    if (dir == null) return;

    await _load('Roboto', '${dir.path}${Platform.pathSeparator}roboto-regular.ttf');
    await _load('MaterialIcons',
        '${dir.path}${Platform.pathSeparator}materialicons-regular.otf');
  }

  static Future<void> _load(String family, String path) async {
    final file = File(path);
    if (!file.existsSync()) return;
    final bytes = await file.readAsBytes();
    final data = ByteData.view(Uint8List.fromList(bytes).buffer);
    // Claiming 'Roboto' — Flutter's default family — makes it the default face
    // everywhere without touching app code.
    await (FontLoader(family)..addFont(Future.value(data))).load();
    loaded[family] = path;
  }

  /// Registers a bundled app font by its asset path, so a golden can render the
  /// glyphs it actually ships with rather than the empty-box fallback. Used for
  /// the Church Slavonic face, whose titla are the whole point of its golden.
  static Future<void> loadAsset(String family, String assetPath) =>
      _load(family, assetPath);

  static Directory? _sdkFontDir() {
    var dir = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 8; i++) {
      final candidate = Directory('${dir.path}${Platform.pathSeparator}artifacts'
          '${Platform.pathSeparator}material_fonts');
      if (candidate.existsSync()) return candidate;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return null;
  }
}
