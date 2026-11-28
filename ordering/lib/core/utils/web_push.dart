// Order alerts for the web build: calls window.gullyPush in web/index.html.
export 'web/web_push_stub.dart'
    if (dart.library.js_interop) 'web/web_push_js.dart';
