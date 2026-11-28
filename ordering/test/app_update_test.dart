import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ordering/core/utils/app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  const store = 'https://play.google.com/store/apps/details?id=com.gullyeats.vendor';

  setUp(() => PackageInfo.setMockInitialValues(
        appName: 'GullyEats',
        packageName: 'com.gullyeats.vendor',
        version: '1.0.1',
        buildNumber: '5',
        buildSignature: '',
      ));

  Future<String?> check(http.Client client) => http.runWithClient(AppUpdate.requiredStoreUrl, () => client);
  http.Client server(int minBuild) => MockClient((r) async {
        expect(r.url.path, endsWith('/vendors/app-version'));
        return http.Response(jsonEncode({'data': {'minBuild': minBuild, 'storeUrl': store}}), 200);
      });

  test('a build older than the minimum must update', () async {
    expect(await check(server(6)), store);
  });

  test('the minimum build itself and newer ones carry on', () async {
    expect(await check(server(5)), isNull);
    expect(await check(server(0)), isNull);
  });

  test('a failed check never locks the vendor out', () async {
    expect(await check(MockClient((_) async => http.Response('down', 500))), isNull);
    expect(await check(MockClient((_) async => throw Exception('offline'))), isNull);
    expect(await check(MockClient((_) async => http.Response('not json', 200))), isNull);
  });
}
