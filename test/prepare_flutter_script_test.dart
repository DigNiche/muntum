import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory sandbox;
  late Directory flutterFolder;
  late String sdkPath;
  late File commandLog;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('muntum-ios-prepare-');
    flutterFolder = await Directory(
      '${sandbox.path}/ios/Flutter',
    ).create(recursive: true);
    sdkPath = '${sandbox.path}/Flutter SDK';
    final backend = File(
      '$sdkPath/packages/flutter_tools/bin/xcode_backend.sh',
    );
    await backend.parent.create(recursive: true);
    await backend.writeAsString(r'''#!/bin/sh
printf '%s\n' "$*" "$FLUTTER_APPLICATION_PATH" > "$COMMAND_LOG"
exit "${BACKEND_EXIT_CODE:-0}"
''');
    commandLog = File('${sandbox.path}/commands.log');
    await File(
      'ios/Flutter/prepare_flutter.sh',
    ).copy('${flutterFolder.path}/prepare_flutter.sh');
  });

  tearDown(() async => sandbox.delete(recursive: true));

  Future<void> writeGeneratedEnvironment() =>
      File('${flutterFolder.path}/flutter_export_environment.sh').writeAsString(
        'export FLUTTER_ROOT="$sdkPath"\n'
        'export FLUTTER_APPLICATION_PATH="${sandbox.path}"\n',
      );

  Future<ProcessResult> run({Map<String, String> environment = const {}}) =>
      Process.run(
        '/bin/sh',
        ['${flutterFolder.path}/prepare_flutter.sh'],
        workingDirectory: Directory.systemTemp.path,
        includeParentEnvironment: false,
        environment: {
          'PATH': '/usr/bin:/bin',
          'COMMAND_LOG': commandLog.path,
          ...environment,
        },
      );

  test(
    'recovers missing Xcode Flutter settings, including SDK paths with spaces',
    () async {
      await writeGeneratedEnvironment();
      final result = await run();
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(await commandLog.readAsLines(), ['prepare', sandbox.path]);
    },
  );

  test(
    'keeps valid Xcode build settings without needing generated fallback',
    () async {
      final result = await run(
        environment: {
          'FLUTTER_ROOT': sdkPath,
          'FLUTTER_APPLICATION_PATH': sandbox.path,
        },
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(await commandLog.readAsLines(), ['prepare', sandbox.path]);
    },
  );

  test(
    'missing generated settings gives actionable error instead of code 127',
    () async {
      final result = await run();
      expect(result.exitCode, 1);
      expect(result.stderr, contains('flutter pub get'));
      expect(commandLog.existsSync(), isFalse);
    },
  );

  test('invalid SDK gives actionable error instead of code 127', () async {
    final result = await run(environment: {'FLUTTER_ROOT': '/missing-sdk'});
    expect(result.exitCode, 1);
    expect(result.stderr, contains('Flutter SDK'));
    expect(commandLog.existsSync(), isFalse);
  });

  test('clean does not require generated Flutter settings', () async {
    expect((await run(environment: {'ACTION': 'clean'})).exitCode, 0);
    expect(commandLog.existsSync(), isFalse);
  });

  test('does not hide backend failures', () async {
    await writeGeneratedEnvironment();
    expect((await run(environment: {'BACKEND_EXIT_CODE': '42'})).exitCode, 42);
  });

  test('shared iOS scheme uses the guarded preparation script', () {
    final scheme = File(
      'ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
    ).readAsStringSync();
    expect(scheme, contains(r'$SRCROOT/Flutter/prepare_flutter.sh'));
  });
}
