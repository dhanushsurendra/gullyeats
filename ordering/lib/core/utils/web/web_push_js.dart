import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject? get _push => globalContext['gullyPush'] as JSObject?;

/// 'unsupported' (an iPhone Safari tab, not the home-screen app), or the
/// browser's permission: 'default', 'granted' or 'denied'.
String webPushState() =>
    (_push?.callMethod<JSString>('state'.toJS))?.toDart ?? 'unsupported';

/// Asks for permission (start it from a tap) and subscribes; the
/// subscription as JSON, or null when the vendor said no.
Future<String?> webPushSubscribe(String key) async {
  final p = _push?.callMethod<JSPromise<JSString?>>('subscribe'.toJS, key.toJS);
  return p == null ? null : (await p.toDart)?.toDart;
}

Future<void> webPushUnsubscribe() async {
  final p = _push?.callMethod<JSPromise<JSAny?>>('unsubscribe'.toJS);
  if (p != null) await p.toDart;
}
