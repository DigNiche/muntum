import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory sandbox;
  late String javaHome;
  late File commandLog;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('muntum-compatibility-');
    await Directory('${sandbox.path}/tool').create();
    await Directory('${sandbox.path}/android').create();
    await File(
      'tool/check_android_compatibility.sh',
    ).copy('${sandbox.path}/tool/check_android_compatibility.sh');
    javaHome = '${sandbox.path}/Java SDK';
    await Directory('$javaHome/bin').create(recursive: true);
    final java = File('$javaHome/bin/java');
    await java.writeAsString(r'''#!/bin/sh
echo "openjdk version \"${FIXTURE_JAVA_VERSION:-21}.0.1\"" >&2
''');
    final gradle = File('${sandbox.path}/android/gradlew');
    await gradle.writeAsString(r'''#!/bin/sh
printf '%s\n' "$@" > "$COMMAND_LOG"
printf 'SDK=%s\n' "$JAVA_HOME"
echo 'Gradle fixture result'
exit "${FIXTURE_GRADLE_EXIT:-0}"
''');
    await Process.run('chmod', ['+x', java.path, gradle.path]);
    commandLog = File('${sandbox.path}/commands.log');
  });

  tearDown(() async => sandbox.delete(recursive: true));

  Future<ProcessResult> run(
    List<String> arguments, {
    Map<String, String> environment = const {},
  }) => Process.run(
    '/bin/bash',
    ['${sandbox.path}/tool/check_android_compatibility.sh', ...arguments],
    workingDirectory: Directory.systemTemp.path,
    includeParentEnvironment: false,
    environment: {
      'PATH': '/usr/bin:/bin',
      'MUNTUM_JAVA_HOME': javaHome,
      'COMMAND_LOG': commandLog.path,
      ...environment,
    },
  );

  test(
    'runs actual Gradle report with an isolated Java SDK, including spaces',
    () async {
      final result = await run([]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(result.stdout, contains('SDK=$javaHome'));
      expect(
        await commandLog.readAsLines(),
        containsAll([
          '-I',
          '../tool/android_compatibility.gradle',
          'checkAndroidCompatibility',
        ]),
      );
    },
  );

  test(
    'strict mode asks Gradle to reject remaining legacy Kotlin plugins',
    () async {
      expect((await run(['--strict'])).exitCode, 0);
      expect(
        await commandLog.readAsLines(),
        contains('-PstrictKotlinCompatibility=true'),
      );
    },
  );

  test(
    'release mode checks real signing settings without a debug fallback',
    () async {
      expect((await run(['--check-release-signing'])).exitCode, 0);
      expect(
        await commandLog.readAsLines(),
        contains(':app:validateReleaseSigning'),
      );
    },
  );

  test('preserves Gradle failure status and diagnostics', () async {
    final result = await run([], environment: {'FIXTURE_GRADLE_EXIT': '42'});
    expect(result.exitCode, 42);
    expect(result.stdout, contains('Gradle fixture result'));
  });

  for (final javaVersion in ['8', '16', '26']) {
    test(
      'rejects unsupported Java $javaVersion before Gradle starts',
      () async {
        final result = await run(
          [],
          environment: {'FIXTURE_JAVA_VERSION': javaVersion},
        );
        expect(result.exitCode, 2);
        expect(result.stderr, contains('17–25'));
        expect(commandLog.existsSync(), isFalse);
      },
    );
  }

  test('rejects a missing explicit SDK before Gradle starts', () async {
    final result = await run(
      [],
      environment: {'MUNTUM_JAVA_HOME': '/missing-sdk'},
    );
    expect(result.exitCode, 2);
    expect(result.stderr, contains('MUNTUM_JAVA_HOME'));
    expect(commandLog.existsSync(), isFalse);
  });

  test('rejects unknown arguments without invoking Gradle', () async {
    expect((await run(['--wrong'])).exitCode, 2);
    expect(commandLog.existsSync(), isFalse);
  });
}
