import 'dart:typed_data';

import 'package:uuid/uuid.dart';

/// Mutable state of one HTTP-triggered conversion job.
final class WebServerJob {
  WebServerJob({required this.id, required this.outputName});

  final String id;
  final String outputName;
  String status = 'running';
  int current = 0;
  int total = 0;
  String message = 'Starting...';
  Uint8List? outputBytes;
  Map<String, Object?>? reportJson;
  bool partialAccepted = false;
  String? error;

  void updateProgress(int current, int total, String message) {
    this.current = current;
    this.total = total;
    this.message = message;
  }

  void complete({
    required Uint8List? outputBytes,
    required Map<String, Object?> reportJson,
    required bool partialAccepted,
  }) {
    this.outputBytes = outputBytes;
    this.reportJson = reportJson;
    this.partialAccepted = partialAccepted;
    message = 'Conversion complete';
    status = 'completed';
  }

  void fail(String message) {
    error = message;
    this.message = 'Failed';
    status = 'failed';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'jobId': id,
    'status': status,
    'progress': <String, Object?>{
      'current': current,
      'total': total,
      'message': message,
    },
    if (status == 'completed') 'outputName': outputName,
    if (status == 'completed') 'partialAccepted': partialAccepted,
    if (reportJson != null) 'report': reportJson,
    if (error != null) 'error': error,
  };
}

/// In-memory registry of active and finished [WebServerJob] instances.
final class ConversionJobStore {
  ConversionJobStore({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;
  final Map<String, WebServerJob> _jobs = <String, WebServerJob>{};

  WebServerJob create({required String outputName}) {
    final job = WebServerJob(id: _uuid.v4(), outputName: outputName);
    _jobs[job.id] = job;
    return job;
  }

  WebServerJob? get(String? jobId) => jobId == null ? null : _jobs[jobId];

  WebServerJob? remove(String? jobId) => jobId == null ? null : _jobs.remove(jobId);

  void clear() => _jobs.clear();
}
