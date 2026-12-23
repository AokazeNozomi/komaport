@TestOn('vm')
library;

import 'dart:io';

import 'package:checks/checks.dart';
import 'package:path/path.dart' as p;
import 'package:test/scaffolding.dart';

Directory _packageDir() {
  for (final candidate in <String>['.', 'packages/komaport_core']) {
    final dir = Directory(candidate);
    final pubspec = File(p.join(dir.path, 'pubspec.yaml'));
    if (pubspec.existsSync() && pubspec.readAsStringSync().contains('name: komaport_core')) return dir;
  }
  throw StateError('komaport_core package directory not found from ${Directory.current.path}');
}

void main() {
  final Directory pkg = _packageDir();

  test('core lib imports no CLI, Flutter, dart:io, loader, HTTP, SQLite, or desktop backend code', () {
    final forbidden = RegExp(
      r'''^\s*(import|export)\s+['"]('''
      'dart:io|dart:ffi|dart:isolate|package:flutter|package:komaport_cli|'
      'package:unisource/|package:unisource_runner/|package:unisource_webview/|'
      'package:unisource_flutter/|package:aidoku_plugin_loader|package:http/|package:sqflite|'
      'package:unisource_api/src/)',
      multiLine: true,
    );
    final offenders = <String>[];
    for (final FileSystemEntity f in Directory(p.join(pkg.path, 'lib')).listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      for (final Match m in forbidden.allMatches(f.readAsStringSync())) {
        offenders.add('${p.relative(f.path, from: pkg.path)}: ${m[0]!.trim()}');
      }
    }
    check(offenders).isEmpty();
  });

  test('pubspec declares no Flutter, CLI, loader, or HTTP dependency', () {
    final String pubspec = File(p.join(pkg.path, 'pubspec.yaml')).readAsStringSync();
    for (final dep in <String>[
      'flutter:',
      'komaport_cli:',
      'unisource:',
      'aidoku_plugin_loader:',
      'http:',
      'sqflite',
    ]) {
      check(pubspec).not((it) => it.contains('  $dep'));
    }
  });
}
