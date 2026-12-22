@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:http/http.dart' as http;
import 'package:komaport_cli/komaport_cli.dart';
import 'package:komaport_cli/src/commands/web_server.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Future<Uint8List> _sampleMihonBackupBytes() => TachiBackup(
  backupManga: const <TachiBackupManga>[
    TachiBackupManga(
      source: 1001,
      url: '/manga/one-piece',
      title: 'One Piece',
      artist: 'Eiichiro Oda',
      author: 'Eiichiro Oda',
      description: 'Pirate adventure',
      genre: <String>['Action'],
      status: 1,
      thumbnailUrl: 'https://example.test/cover.jpg',
      dateAdded: 1700000000000,
      viewer: 0,
      chapters: <TachiBackupChapter>[
        TachiBackupChapter(
          url: '/ch/1',
          name: 'Chapter 1',
          scanlator: 'Official',
          read: true,
          bookmark: true,
          lastPageRead: 5,
          dateFetch: 1700000000000,
          dateUpload: 1700000000000,
          chapterNumber: 1.0,
          sourceOrder: 0,
          lastModifiedAt: 1700000000000,
        ),
      ],
      categories: <int>[0],
      tracking: <TachiBackupTracking>[],
      favorite: true,
      chapterFlags: 0,
      viewerFlags: 0,
      history: <TachiBackupHistory>[],
    ),
  ],
  backupCategories: <TachiBackupCategory>[
    TachiBackupCategory(name: 'Favorites', order: 0, flags: 0),
  ],
  backupSources: const <TachiBackupSource>[
    TachiBackupSource(name: 'ExampleSource', sourceId: 1001),
  ],
).toData();

Future<Map<String, Object?>> _pollUntilDone(http.Client client, String base, String jobId) async {
  final DateTime deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    final http.Response res = await client.get(Uri.parse('$base/api/v1/conversions/$jobId'));
    check(res.statusCode).equals(200);
    final json = jsonDecode(res.body) as Map<String, Object?>;
    final status = json['status']! as String;
    if (status == 'completed' || status == 'failed') return json;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  fail('Conversion job $jobId did not finish within 15s');
}

void main() {
  test('Relic server serves health, CORS, static SPA fallback, and job error paths', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('komaport_serve_test_');
    final webDir = Directory(p.join(tmp.path, 'web'))..createSync();
    File(p.join(webDir.path, 'index.html')).writeAsStringSync('<html><body>mbc-web</body></html>');

    final ConversionWebServer server = await ConversionWebServer.start(
      WebServerConfig(
        port: 0,
        webDirectory: webDir,
        corsOrigin: 'https://example.test',
        dataDirectory: Directory(p.join(tmp.path, 'data')),
      ),
    );
    final client = http.Client();
    final base = 'http://${server.address}:${server.port}';
    try {
      final http.Response health = await client.get(Uri.parse('$base/api/v1/health'));
      check(health.statusCode).equals(200);
      check(health.headers['access-control-allow-origin']).equals('https://example.test');
      final healthJson = jsonDecode(health.body) as Map<String, Object?>;
      check(healthJson['ok']).equals(true);
      final runtimes = healthJson['runtimes']! as Map<String, Object?>;
      check(runtimes['aidoku']).equals(true);
      check(runtimes['paperback']).equals(true);

      final http.Response index = await client.get(Uri.parse('$base/'));
      check(index.statusCode).equals(200);
      check(index.body).contains('mbc-web');
      final http.Response spa = await client.get(Uri.parse('$base/convert/step-2'));
      check(spa.statusCode).equals(200);
      check(spa.body).contains('mbc-web');

      final http.Response missing = await client.get(Uri.parse('$base/api/v1/conversions/does-not-exist'));
      check(missing.statusCode).equals(404);

      final http.Response bad = await client.post(
        Uri.parse('$base/api/v1/conversions'),
        headers: const <String, String>{'content-type': 'application/json'},
        body: jsonEncode(<String, Object?>{'sourceFormat': 'mihon'}),
      );
      check(bad.statusCode).equals(400);
    } finally {
      client.close();
      await server.close();
      tmp.deleteSync(recursive: true);
    }
  });

  test('POST -> poll -> download -> DELETE runs a real Mihon -> Tachimanga conversion end-to-end', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('komaport_serve_e2e_');
    final ConversionWebServer server = await ConversionWebServer.start(
      WebServerConfig(
        port: 0,
        dataDirectory: Directory(p.join(tmp.path, 'data')),
      ),
    );
    final client = http.Client();
    final base = 'http://${server.address}:${server.port}';
    try {
      final Uint8List inputBytes = await _sampleMihonBackupBytes();
      final http.Response startRes = await client.post(
        Uri.parse('$base/api/v1/conversions'),
        headers: const <String, String>{'content-type': 'application/json'},
        body: jsonEncode(<String, Object?>{
          'inputBase64': base64Encode(inputBytes),
          'inputName': 'library.tachibk',
          'sourceFormat': 'mihon',
          'targetFormat': 'tachimanga',
        }),
      );
      check(startRes.statusCode).equals(202);
      final jobId = (jsonDecode(startRes.body) as Map<String, Object?>)['jobId']! as String;

      final Map<String, Object?> done = await _pollUntilDone(client, base, jobId);
      check(done['status']).equals('completed');
      check(done['outputName']).equals('library_converted.tmb');
      final report = done['report']! as Map<String, Object?>;
      final List<Map<String, Object?>> entries = (report['entries']! as List<Object?>).cast<Map<String, Object?>>();
      check(entries.where((Map<String, Object?> e) => e['disposition'] == 'transferred').length).equals(2);
      check(entries.any((Map<String, Object?> e) => e['kind'] == 'manga' && e['manga'] == 'One Piece')).isTrue();

      final http.Response outputRes = await client.get(Uri.parse('$base/api/v1/conversions/$jobId/output'));
      check(outputRes.statusCode).equals(200);
      final TachimangaBackup decoded = await TachimangaBackup.fromData(outputRes.bodyBytes);
      check(decoded.db.mangaTable.map((TachimangaBackupManga m) => m.title)).deepEquals(<String>['One Piece']);
      final TachimangaBackupChapter ch = decoded.db.chapterTable.single;
      check(ch.name).equals('Chapter 1');
      check(ch.read).isTrue();
      check(ch.bookmark).isTrue();
      check(ch.lastPageRead).equals(5);
      check(decoded.db.categoryTable.map((TachimangaBackupCategory c) => c.name)).contains('Favorites');
      check(decoded.db.categoryMangaTable).isNotEmpty();

      final http.Response delRes = await client.delete(Uri.parse('$base/api/v1/conversions/$jobId'));
      check(delRes.statusCode).equals(200);
      final http.Response afterDelete = await client.get(Uri.parse('$base/api/v1/conversions/$jobId'));
      check(afterDelete.statusCode).equals(404);
    } finally {
      client.close();
      await server.close();
      tmp.deleteSync(recursive: true);
    }
  });

  test('corrupt backup bytes fail direct conversion without producing output', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('komaport_serve_corrupt_');
    final ConversionWebServer server = await ConversionWebServer.start(
      WebServerConfig(
        port: 0,
        dataDirectory: Directory(p.join(tmp.path, 'data')),
      ),
    );
    final client = http.Client();
    final base = 'http://${server.address}:${server.port}';
    try {
      final http.Response startRes = await client.post(
        Uri.parse('$base/api/v1/conversions'),
        headers: const <String, String>{'content-type': 'application/json'},
        body: jsonEncode(<String, Object?>{
          'inputBase64': base64Encode(utf8.encode('not-a-valid-paperback-zip')),
          'sourceFormat': 'paperback',
          'targetFormat': 'tachimanga',
        }),
      );
      check(startRes.statusCode).equals(202);
      final jobId = (jsonDecode(startRes.body) as Map<String, Object?>)['jobId']! as String;

      final Map<String, Object?> done = await _pollUntilDone(client, base, jobId);
      check(done['status']).equals('failed');
      check(done['error'] as String?).isNotNull().isNotEmpty();

      final http.Response outputRes = await client.get(Uri.parse('$base/api/v1/conversions/$jobId/output'));
      check(outputRes.statusCode).equals(409);
    } finally {
      client.close();
      await server.close();
      tmp.deleteSync(recursive: true);
    }
  });

  test('unreachable repository fails cross-ecosystem conversion without producing output', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('komaport_serve_repo_fail_');
    final ConversionWebServer server = await ConversionWebServer.start(
      WebServerConfig(
        port: 0,
        dataDirectory: Directory(p.join(tmp.path, 'data')),
      ),
    );
    final client = http.Client();
    final base = 'http://${server.address}:${server.port}';
    try {
      final Uint8List validMihon = await _sampleMihonBackupBytes();
      final http.Response startRes = await client.post(
        Uri.parse('$base/api/v1/conversions'),
        headers: const <String, String>{'content-type': 'application/json'},
        body: jsonEncode(<String, Object?>{
          'inputBase64': base64Encode(validMihon),
          'sourceFormat': 'mihon',
          'targetFormat': 'aidoku',
          'repoUrls': <String>['http://127.0.0.1:1/index.json'],
          'extensions': <String>['en.test'],
        }),
      );
      check(startRes.statusCode).equals(202);
      final jobId = (jsonDecode(startRes.body) as Map<String, Object?>)['jobId']! as String;

      final Map<String, Object?> done = await _pollUntilDone(client, base, jobId);
      check(done['status']).equals('failed');
      check(done['error'] as String?).isNotNull().isNotEmpty();

      final http.Response outputRes = await client.get(Uri.parse('$base/api/v1/conversions/$jobId/output'));
      check(outputRes.statusCode).equals(409);
    } finally {
      client.close();
      await server.close();
      tmp.deleteSync(recursive: true);
    }
  });
}
