// Where the bundled database lives depends on the platform: a file in the app's
// support directory on Android, iOS and the desktops; the browser's own storage
// (SQLite compiled to WebAssembly) on the web.
export 'database_platform_io.dart'
    if (dart.library.js_interop) 'database_platform_web.dart';
