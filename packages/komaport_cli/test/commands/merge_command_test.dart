@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:args/command_runner.dart';
import 'package:checks/checks.dart';
import 'package:komaport_cli/komaport_cli.dart';
import 'package:komaport_cli/src/commands/merge_command.dart';
import 'package:path/path.dart' as p;
import 'package:test/scaffolding.dart';

Future<Uint8List> _aidokuBytes({
  required List<
    ({String mangaId, String title, String chapterId, double chapterNum, bool completed, DateTime dateRead})
  >
  items,
}) => AidokuBackup(
  library: <AidokuBackupLibraryManga>{
    for (final item in items)
      AidokuBackupLibraryManga(
        lastUpdated: item.dateRead,
        lastOpened: item.dateRead,
        lastRead: item.dateRead,
        dateAdded: item.dateRead,
        categories: const <String>['Reading'],
        mangaId: item.mangaId,
        sourceId: 'multi.mangadex',
      ),
  },
  history: <AidokuBackupHistory>{
    for (final item in items)
      AidokuBackupHistory(
        progress: item.completed ? -1 : 4,
        total: 20,
        dateRead: item.dateRead,
        sourceId: 'multi.mangadex',
        chapterId: item.chapterId,
        mangaId: item.mangaId,
        completed: item.completed,
      ),
  },
  manga: <AidokuBackupManga>{
    for (final item in items)
      AidokuBackupManga(
        id: item.mangaId,
        sourceId: 'multi.mangadex',
        title: item.title,
        author: 'Author',
        artist: 'Artist',
        desc: 'Desc',
        tags: const <String>['Action'],
        status: AidokuPublishingStatus.ongoing,
        viewer: AidokuMangaViewer.rtl,
      ),
  },
  chapters: <AidokuBackupChapter>{
    for (final item in items)
      AidokuBackupChapter(
        sourceId: 'multi.mangadex',
        mangaId: item.mangaId,
        id: item.chapterId,
        title: 'Chapter ${item.chapterNum.toInt()}',
        scanlator: 'Group',
        lang: 'en',
        chapter: item.chapterNum,
        volume: null,
        dateUploaded: item.dateRead,
        sourceOrder: item.chapterNum.toInt(),
      ),
  },
  trackItems: null,
  categories: const <String>{'Reading'},
  sources: const <String>{'multi.mangadex'},
  date: items.first.dateRead,
  name: items.first.title,
  version: '0.6',
).toData();

void main() {
  test('MergeCommand deduplicates overlapping manga and unions chapters/history across two .aib backups', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('komaport_merge_cmd_');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final firstFile = File(p.join(tmp.path, 'first.aib'))
      ..writeAsBytesSync(
        await _aidokuBytes(
          items:
              <
                ({String mangaId, String title, String chapterId, double chapterNum, bool completed, DateTime dateRead})
              >[
                (
                  mangaId: 'm1',
                  title: 'Series One',
                  chapterId: 'c1',
                  chapterNum: 1,
                  completed: true,
                  dateRead: DateTime.utc(2024, 1, 10),
                ),
              ],
        ),
      );
    final secondFile = File(p.join(tmp.path, 'second.aib'))
      ..writeAsBytesSync(
        await _aidokuBytes(
          items:
              <
                ({String mangaId, String title, String chapterId, double chapterNum, bool completed, DateTime dateRead})
              >[
                (
                  mangaId: 'm1',
                  title: 'Series One',
                  chapterId: 'c1b',
                  chapterNum: 2,
                  completed: false,
                  dateRead: DateTime.utc(2024, 2, 10),
                ),
                (
                  mangaId: 'm2',
                  title: 'Series Two',
                  chapterId: 'c2',
                  chapterNum: 1,
                  completed: false,
                  dateRead: DateTime.utc(2024, 2, 11),
                ),
              ],
        ),
      );
    final outDir = Directory(p.join(tmp.path, 'out'));

    final runner = CommandRunner<void>('mbc', 'test')..addCommand(MergeCommand());
    await runner.run(<String>[
      'merge',
      '--backup',
      firstFile.path,
      '--other',
      secondFile.path,
      '--output',
      outDir.path,
    ]);

    final mergedFile = File(p.join(outDir.path, 'first_MergedWith_second.aib'));
    check(mergedFile.existsSync()).isTrue();
    final AidokuBackup merged = AidokuBackup.fromData(mergedFile.readAsBytesSync());
    // Overlapping m1 is deduplicated; unique m1 + m2 remain.
    check(merged.manga!.map((AidokuBackupManga m) => m.title).toSet()).deepEquals(<String>{'Series One', 'Series Two'});
    check(merged.manga!.length).equals(2);
    check(merged.library!.length).equals(2);
    // Chapters and history from both backups are unioned.
    check(merged.chapters!.map((AidokuBackupChapter c) => c.id).toSet()).deepEquals(<String>{'c1', 'c1b', 'c2'});
    final historyByChapter = <String, AidokuBackupHistory>{
      for (final AidokuBackupHistory h in merged.history!) h.chapterId: h,
    };
    check(historyByChapter.keys.toSet()).deepEquals(<String>{'c1', 'c1b', 'c2'});
    check(historyByChapter['c1']!.completed).isTrue();
    check(historyByChapter['c1b']!.completed).isFalse();
    check(historyByChapter['c1b']!.progress).equals(4);
  });

  test('MergeCommand rejects missing files and non-.aib extensions with descriptive UsageException', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('komaport_merge_err_');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final wrongExt = File(p.join(tmp.path, 'bad.tachibk'))..writeAsBytesSync(<int>[1, 2, 3]);
    final validPath = File(p.join(tmp.path, 'good.aib'))..writeAsBytesSync(<int>[1, 2, 3]);

    final runner = CommandRunner<void>('mbc', 'test')..addCommand(MergeCommand());
    await check(
      runner.run(<String>['merge', '-f', p.join(tmp.path, 'missing.aib'), '-m', validPath.path]),
    ).throws<UsageException>(
      (Subject<UsageException> e) => e.has((UsageException u) => u.message, 'message').contains('does not exist'),
    );
    await check(
      runner.run(<String>['merge', '-f', wrongExt.path, '-m', validPath.path]),
    ).throws<UsageException>(
      (Subject<UsageException> e) =>
          e.has((UsageException u) => u.message, 'message').contains('".tachibk" not supported'),
    );
  });
}
