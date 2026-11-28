import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:ordering/core/constants/api_constants.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// App updates. Two parts:
/// - [requiredStoreUrl]: the server's oldest allowed build
///   (`GET /vendors/app-version`); an older app shows "Please update".
/// - [offerPlayUpdate]: Google Play's own update prompt, downloaded in the
///   background and installed at the next app start, never mid-rush.
class AppUpdate {
  /// Where to get a newer app when this build is too old, else null. A failed
  /// check (offline, server down) is null too: never lock a vendor out over it.
  static Future<String?> requiredStoreUrl() async {
    if (kIsWeb) return null; // the web build is always the latest deploy
    try {
      final res = await http
          .get(Uri.parse('${ApiConstants.vendors}/app-version'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body)['data'] as Map<String, dynamic>;
      final build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
      final minBuild = (data['minBuild'] as num?)?.toInt() ?? 0;
      return build < minBuild ? data['storeUrl'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  /// Installs an update Play already downloaded (this restarts the app, so
  /// it runs only at startup), else starts downloading an available one.
  /// Does nothing on apps not installed from Play, or off Android.
  static Future<void> offerPlayUpdate() async {
    if (kDebugMode || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.installStatus == InstallStatus.downloaded) {
        await InAppUpdate.completeFlexibleUpdate();
      } else if (info.updateAvailability == UpdateAvailability.updateAvailable &&
          info.flexibleUpdateAllowed) {
        await InAppUpdate.startFlexibleUpdate();
      }
    } catch (_) {
      // Sideloaded APKs and phones without Play throw here: nothing to offer.
    }
  }
}
