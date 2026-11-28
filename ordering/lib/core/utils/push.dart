import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ordering/core/constants/api_constants.dart';
import 'package:ordering/core/utils/web_push.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the Home banner asks a web vendor for (see [Push.webPrompt]).
enum WebPushPrompt { turnOn, addToHomeScreen }

/// Pushes from the backend (utils/push.js), for when the app is in the
/// background or closed: new orders (the socket only reaches an open app)
/// and platform-fee reminders, whose tap opens the payment screen (see
/// [feeTap]). Android shows them itself on the channels MainActivity.kt
/// creates; in the foreground they are not shown, since the socket already
/// rings and the home screen shows the fee banner. Every call swallows errors, so a
/// phone without Google services (or a test) just gets no pushes.
class Push {
  Push._();

  static StreamSubscription<String>? _registered;
  static bool _tapsWatched = false;

  /// The cart of a tapped fee reminder, until HomeScreen opens its payment
  /// screen (switching to that cart first). Null when there's none.
  static final feeTap = ValueNotifier<String?>(null);

  /// Asks for notification permission (Android 13+), registers with Firebase
  /// and sends this phone's installation ID to the server for the logged-in
  /// user (again whenever Firebase issues a new one). Safe on every start.
  static Future<void> register(String authToken) async {
    if (kIsWeb) return _registerWeb(authToken);
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await _registered?.cancel();
      _registered = messaging.onRegistered.listen((id) => _send(authToken, id));
      await messaging.register();
      if (!_tapsWatched) {
        _tapsWatched = true;
        FirebaseMessaging.onMessageOpenedApp.listen(_onTap);
        // The push that started the app, when it was closed.
        final initial = await messaging.getInitialMessage();
        if (initial != null) _onTap(initial);
      }
    } catch (e) {
      debugPrint('Push setup failed: $e');
    }
  }

  /// On logout: the ID stops working, so this phone gets no more pushes
  /// (the server drops it on its next send). The next login registers again.
  static Future<void> unregister() async {
    try {
      await _registered?.cancel();
      _registered = null;
      if (kIsWeb) {
        webPrompt.value = null;
        return webPushUnsubscribe();
      }
      if (Firebase.apps.isNotEmpty) await FirebaseMessaging.instance.unregister();
    } catch (e) {
      debugPrint('Push logout failed: $e');
    }
  }

  // ---- Web (iPhone vendors): standard Web Push, see web/push-sw.js ----

  /// What the Home banner asks for: turn alerts on, or (an iPhone Safari
  /// tab, where pushes can't work) add the app to the Home Screen. Null when
  /// nothing: alerts are on, refused, closed with X, or the server has none.
  static final webPrompt = ValueNotifier<WebPushPrompt?>(null);
  static const _webPromptHiddenKey = 'web_push_prompt_hidden';
  static String? _webToken;
  static String? _webKey;

  static Future<void> _registerWeb(String authToken) async {
    _webToken = authToken;
    // A tapped fee reminder opens the app at ?fee=<cartId>.
    // shortcut: the query stays until the app navigates, so a manual reload re-opens the payment screen; clear it with history.replaceState if that annoys.
    final fee = Uri.base.queryParameters['fee'];
    if (fee != null && !_tapsWatched) {
      _tapsWatched = true;
      feeTap.value = fee;
    }
    try {
      final res = await http
          .get(Uri.parse('${ApiConstants.orders}/push-key'))
          .timeout(const Duration(seconds: 10));
      _webKey = (jsonDecode(res.body)['data'] as Map?)?['publicKey'] as String?;
      if (_webKey == null) return;
      final state = webPushState();
      // Already allowed: re-send, so the server's copy stays current.
      if (state == 'granted') return _subscribeWeb();
      final prompt = switch (state) {
        'default' => WebPushPrompt.turnOn,
        'unsupported' when defaultTargetPlatform == TargetPlatform.iOS =>
          WebPushPrompt.addToHomeScreen,
        _ => null,
      };
      final prefs = await SharedPreferences.getInstance();
      webPrompt.value =
          prefs.getString(_webPromptHiddenKey) == prompt?.name ? null : prompt;
    } catch (e) {
      debugPrint('Web push setup failed: $e');
    }
  }

  /// The banner's TURN ON. Call it straight from the tap: iPhone asks for
  /// permission only from one, and the request starts before any await.
  static Future<void> turnOnWebPush() async {
    await _subscribeWeb();
    webPrompt.value = null;
  }

  /// The banner's X: not shown again on this phone (for that prompt).
  static Future<void> hideWebPrompt() async {
    final prompt = webPrompt.value;
    webPrompt.value = null;
    if (prompt == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webPromptHiddenKey, prompt.name);
  }

  static Future<void> _subscribeWeb() async {
    try {
      final key = _webKey;
      if (key == null) return;
      final subscription = await webPushSubscribe(key);
      if (subscription == null) return;
      await http
          .post(
            Uri.parse('${ApiConstants.vendors}/web-push'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_webToken',
            },
            body: '{"subscription":$subscription}',
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Web push subscribe failed: $e');
    }
  }

  static void _onTap(RemoteMessage message) {
    if (message.data['type'] == 'fee') feeTap.value = message.data['cartId'];
  }

  static Future<void> _send(String authToken, String id) async {
    try {
      await http
          .post(
            Uri.parse('${ApiConstants.vendors}/push-id'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $authToken',
            },
            body: json.encode({'id': id}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Push ID upload failed: $e');
    }
  }
}
