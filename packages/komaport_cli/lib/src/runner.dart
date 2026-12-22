import 'package:args/command_runner.dart';

import 'package:komaport_cli/src/commands/convert_command.dart';
import 'package:komaport_cli/src/commands/merge_command.dart';
import 'package:komaport_cli/src/commands/serve_command.dart';

Future<void> runApp(List<String> arguments) async {
  final runner = CommandRunner<void>('komaport', 'A utility CLI for converting and merging manga reader backups.')
    ..addCommand(ConvertCommand())
    ..addCommand(MergeCommand())
    ..addCommand(ServeCommand());
  await runner.run(arguments);
}
