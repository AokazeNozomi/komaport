import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:desktop_webview/desktop_webview.dart' show DesktopBrowserPort;
import 'package:komaport_cli/src/commands/conversion_composition.dart';
import 'package:komaport_cli/src/commands/desktop_runtime.dart';
import 'package:komaport_cli/src/commands/file_stores.dart';
import 'package:komaport_cli/src/commands/headless_conversion_runner.dart';
import 'package:komaport_cli/src/commands/web_server_jobs.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:path/path.dart' as p;
import 'package:relic/relic.dart';
import 'package:source_runtime/source_runtime.dart';

String _identityParam(String v) => v;
const _jobIdParam = PathParam<String>(#jobId, _identityParam);

/// Configuration for [ConversionWebServer].
final class WebServerConfig {
  const WebServerConfig({
    this.host = '127.0.0.1',
    this.port = 8080,
    this.webDirectory,
    this.corsOrigin,
    this.tachiRuntimeManifest,
    this.webviewHelperManifest,
    this.dataDirectory,
    this.maxUploadBytes = 64 * 1024 * 1024,
    this.onLog,
  });

  final String host;
  final int port;

  /// Optional built Flutter Web directory to serve alongside `/api/v1/*`.
  final Directory? webDirectory;

  /// Value for `Access-Control-Allow-Origin`, or `null` for same-origin only.
  final String? corsOrigin;

  /// Explicit path to `tachi-runtime.json`, if overriding discovery.
  final String? tachiRuntimeManifest;

  /// Explicit path to `runtime-artifacts.json`, if overriding discovery.
  final String? webviewHelperManifest;

  /// Persistent cache/config directory (defaults to [userConfigDirectory]).
  final Directory? dataDirectory;

  /// Maximum HTTP request body size for `/api/v1/conversions`.
  final int maxUploadBytes;

  final void Function(String line)? onLog;
}

/// Self-hosted Relic HTTP server (and optional static Flutter Web host)
/// exposing the desktop source-runner stack (Aidoku, Paperback, Tachi, WebView)
/// to browser clients without CORS restrictions.
final class ConversionWebServer {
  ConversionWebServer._({
    required this.config,
    required this._server,
    required this._formats,
    required this._runner,
    required this._browser,
    required this._browserUnavailable,
    required this.address,
  });

  final WebServerConfig config;
  final RelicServer _server;
  final FormatRegistry _formats;
  final HeadlessConversionRunner _runner;
  final DesktopBrowserPort? _browser;
  final String? _browserUnavailable;
  final String address;
  final ConversionJobStore _jobs = ConversionJobStore();

  /// Actual bound port (useful when [WebServerConfig.port] is `0`).
  int get port => _server.port;

  /// Starts listening on [WebServerConfig.host]:[WebServerConfig.port].
  static Future<ConversionWebServer> start(WebServerConfig config) async {
    final Directory dataRoot = config.dataDirectory ?? Directory(userConfigDirectory())
      ..createSync(recursive: true);
    final Directory? devRoot = developmentRepositoryRoot();
    final (DesktopBrowserPort? browser, String? browserUnavailable) = createCliBrowserPort(
      interactive: false,
      dataRoot: Directory(p.join(dataRoot.path, 'cache', 'webview')),
      manifest: locateWebViewHelperManifest(
        explicit: config.webviewHelperManifest,
        developmentRoot: devRoot,
      ),
      onLog: config.onLog,
    );

    final FormatRegistry formats = cliFormatRegistry();
    final runner = HeadlessConversionRunner(
      formats: formats,
      dataRoot: dataRoot,
      developmentRoot: devRoot,
      browser: browser,
      tachiRuntimeManifest: config.tachiRuntimeManifest,
      onLog: config.onLog,
    );

    final bindAddress = InternetAddress(config.host);
    late final ConversionWebServer instance;
    final RelicApp app = _buildApp(() => instance, config);
    final RelicServer relicServer = await app.serve(
      address: bindAddress,
      port: config.port,
    );
    return instance = ConversionWebServer._(
      config: config,
      server: relicServer,
      formats: formats,
      runner: runner,
      browser: browser,
      browserUnavailable: browserUnavailable,
      address: bindAddress.address,
    );
  }

  static RelicApp _buildApp(
    ConversionWebServer Function() getServer,
    WebServerConfig config,
  ) {
    final app = RelicApp();
    if (config.corsOrigin != null && config.corsOrigin!.isNotEmpty) {
      app.use('/', _corsMiddleware(config.corsOrigin!));
    }

    app
      ..get('/api/v1/health', (Request req) => getServer()._handleHealth(req))
      ..post(
        '/api/v1/conversions',
        (Request req) => getServer()._handleStartConversion(req),
      )
      ..get(
        '/api/v1/conversions/:jobId',
        (Request req) => getServer()._handleGetJob(req),
      )
      ..delete(
        '/api/v1/conversions/:jobId',
        (Request req) => getServer()._handleDeleteJob(req),
      )
      ..get(
        '/api/v1/conversions/:jobId/output',
        (Request req) => getServer()._handleDownloadOutput(req),
      );

    final Directory? webDir = config.webDirectory;
    if (webDir != null) {
      final indexFile = File(p.join(webDir.path, 'index.html'));
      final Handler staticHandler = StaticHandler.directory(
        webDir,
        cacheControl: (_, _) => CacheControlHeader(noCache: true),
        defaultHandler: (Request req) {
          if (req.url.path.startsWith('/api/')) {
            return _jsonResponse(404, <String, Object?>{
              'error': 'Unknown API endpoint',
            });
          }
          if (!indexFile.existsSync()) {
            return Response.notFound();
          }
          return Response.ok(
            body: Body.fromString(
              indexFile.readAsStringSync(),
              mimeType: MimeType.html,
            ),
          );
        },
      ).asHandler;
      app.fallback = staticHandler;
    } else {
      app.fallback = (Request req) => _jsonResponse(404, <String, Object?>{
        'error': 'Not found',
      });
    }
    return app;
  }

  static Middleware _corsMiddleware(String origin) => (Handler next) {
    final corsHeaders = <String, List<String>>{
      'access-control-allow-origin': <String>[origin],
      'access-control-allow-methods': <String>['GET, POST, DELETE, OPTIONS'],
      'access-control-allow-headers': <String>['content-type, authorization'],
    };
    return (Request req) async {
      if (req.method == Method.options) {
        return Response.noContent(headers: Headers.fromMap(corsHeaders));
      }
      final Result result = await next(req);
      if (result is Response) {
        final merged = <String, List<String>>{};
        result.headers.forEach((HeaderName k, String v) {
          merged.putIfAbsent(k.lower, () => <String>[]).add(v);
        });
        merged.addAll(corsHeaders);
        return result.copyWith(headers: Headers.fromMap(merged));
      }
      return result;
    };
  };

  /// Stops accepting requests and disposes the desktop browser helper.
  Future<void> close() async {
    _jobs.clear();
    await _server.close(force: true);
    await _browser?.dispose();
  }

  Response _handleHealth(Request req) {
    final SourceFailure? tachiErr = _runner.probeTachi();
    return _jsonResponse(200, <String, Object?>{
      'ok': true,
      'runtimes': <String, Object?>{
        'aidoku': true,
        'paperback': true,
        'tachi': tachiErr == null,
        if (tachiErr != null) 'tachiUnavailableReason': tachiErr.message,
      },
      'browser': _browser != null,
      if (_browserUnavailable != null) 'browserUnavailableReason': _browserUnavailable,
      'formats': <String, Object?>{
        'inputs': <String>[
          for (final BackupFormat f in BackupFormat.values)
            if (_formats.codecFor(f) != null) f.alias,
        ],
        'outputs': <String>[
          for (final BackupFormat f in _formats.outputFormats) f.alias,
        ],
      },
    });
  }

  Future<Response> _handleStartConversion(Request req) async {
    final String rawBody;
    try {
      rawBody = await req.readAsString(maxLength: config.maxUploadBytes);
    } on MaxBodySizeExceeded {
      return _jsonResponse(413, <String, Object?>{
        'error': 'Payload exceeds ${config.maxUploadBytes} bytes limit',
      });
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException catch (e) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Invalid JSON body: ${e.message}',
      });
    }
    if (decoded is! Map<String, Object?>) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Expected a JSON object body',
      });
    }

    final Object? rawB64 = decoded['inputBase64'];
    final Object? rawSource = decoded['sourceFormat'];
    final Object? rawTarget = decoded['targetFormat'];
    if (rawB64 is! String || rawSource is! String || rawTarget is! String) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Required fields: inputBase64 (string), sourceFormat (string), targetFormat (string)',
      });
    }

    final Uint8List inputBytes;
    try {
      inputBytes = base64Decode(rawB64);
    } on FormatException catch (e) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Invalid base64 in inputBase64: ${e.message}',
      });
    }

    final BackupFormat? sourceFormat = _findFormat(rawSource);
    final BackupFormat? targetFormat = _findFormat(rawTarget);
    if (sourceFormat == null || targetFormat == null) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Unsupported format(s): sourceFormat="$rawSource", targetFormat="$rawTarget"',
      });
    }

    final String inputName = (decoded['inputName'] as String?) ?? 'backup';
    final List<String> repoUrls = _stringList(decoded['repoUrls']);
    final Set<String> extensionIds = _stringList(decoded['extensions']).toSet();
    final Set<String> sourceIds = _stringList(decoded['sources']).toSet();
    final forceMigration = decoded['forceMigration'] == true;
    final acceptPartial = decoded['acceptPartial'] == true;
    final Map<Uri, String> trustPins = _parseTrustPins(decoded['trustPins']);

    final String baseName = p.basenameWithoutExtension(inputName);
    final outputName = '${baseName}_converted${targetFormat.extensions.first}';
    final WebServerJob job = _jobs.create(outputName: outputName);

    unawaited(
      _runner.run(
        job: job,
        request: ConversionRequest(
          input: inputBytes,
          inputName: inputName,
          sourceFormat: sourceFormat,
          targetFormat: targetFormat,
          repoUrls: repoUrls,
          sources: sourceIds,
          forceMigration: forceMigration,
        ),
        extensionIds: extensionIds,
        sourceIds: sourceIds,
        acceptPartial: acceptPartial,
        trustPins: trustPins,
      ),
    );

    return _jsonResponse(202, <String, Object?>{
      'jobId': job.id,
      'status': job.status,
    });
  }

  Response _handleGetJob(Request req) {
    final String? jobId = req.pathParameters[_jobIdParam];
    final WebServerJob? job = _jobs.get(jobId);
    if (job == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Unknown conversion job "$jobId"',
      });
    }
    return _jsonResponse(200, job.toJson());
  }

  Response _handleDeleteJob(Request req) {
    final String? jobId = req.pathParameters[_jobIdParam];
    final WebServerJob? job = _jobs.remove(jobId);
    if (job == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Unknown conversion job "$jobId"',
      });
    }
    return _jsonResponse(200, <String, Object?>{'deleted': true});
  }

  Response _handleDownloadOutput(Request req) {
    final String? jobId = req.pathParameters[_jobIdParam];
    final WebServerJob? job = _jobs.get(jobId);
    if (job == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Unknown conversion job "$jobId"',
      });
    }
    final Uint8List? bytes = job.outputBytes;
    if (bytes == null) {
      return _jsonResponse(409, <String, Object?>{
        'error': 'Job "${job.id}" has no output yet (status: ${job.status})',
      });
    }
    return Response.ok(
      body: Body.fromData(bytes, mimeType: MimeType.octetStream),
      headers: Headers.fromMap(<String, List<String>>{
        'content-disposition': <String>[
          'attachment; filename="${job.outputName}"',
        ],
      }),
    );
  }

  static Response _jsonResponse(int statusCode, Map<String, Object?> body) => Response(
    statusCode,
    body: Body.fromString(jsonEncode(body), mimeType: MimeType.json),
  );

  static BackupFormat? _findFormat(String alias) {
    final String lower = alias.toLowerCase();
    for (final BackupFormat f in BackupFormat.values) {
      if (f.alias.toLowerCase() == lower) return f;
    }
    return null;
  }

  static List<String> _stringList(Object? raw) => raw is List<Object?>
      ? <String>[
          for (final Object? v in raw)
            if (v is String) v,
        ]
      : const <String>[];

  static Map<Uri, String> _parseTrustPins(Object? raw) {
    if (raw is! Map<String, Object?>) return const <Uri, String>{};
    final pins = <Uri, String>{};
    for (final MapEntry<String, Object?> entry in raw.entries) {
      final Uri? uri = Uri.tryParse(entry.key);
      if (uri != null && entry.value is String) {
        pins[uri] = entry.value! as String;
      }
    }
    return pins;
  }
}
