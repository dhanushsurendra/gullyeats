{{flutter_js}}
{{flutter_build_config}}

// No Flutter service worker: it is deprecated, and on this scope it would
// replace push-sw.js (order alerts) and then unregister itself.
_flutter.loader.load();
