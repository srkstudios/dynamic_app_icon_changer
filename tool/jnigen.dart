// Regenerates the JNI bindings for the Android bridge.
//
//   cd example && flutter build apk --debug   # compiles the Kotlin sources
//   cd .. && dart run tool/jnigen.dart
//
// Re-run whenever the public API of DynamicIconBridge.kt changes.

import 'dart:io';

import 'package:jnigen/jnigen.dart';

const _package = 'com.srkstudios.dynamic_app_icon_changer';

Future<void> main() async {
  final root = Platform.script.resolve('../');
  // JNIgen reads compiled classes for Kotlin; the example build produces them.
  final kotlinClasses = root.resolve(
    'example/build/dynamic_app_icon_changer/tmp/kotlin-classes/debug/',
  );
  if (!Directory.fromUri(kotlinClasses).existsSync()) {
    stderr.writeln(
      'Missing ${kotlinClasses.toFilePath()}.\n'
      'Run `flutter build apk --debug` in example/ first.',
    );
    exitCode = 1;
    return;
  }

  await JniGenerator(
    input: Input(
      classes: [
        '$_package.DynamicIconBridge',
        '$_package.DynamicIconError',
        '$_package.ScheduleSnapshot',
      ],
      classPath: [kotlinClasses],
      androidSdk: AndroidSdk(versions: [36], sdkRoot: _androidSdkRoot()),
    ),
    output: Output(
      dart: DartOutput(
        path: root.resolve('lib/src/android/bindings.g.dart'),
        structure: OutputStructure.singleFile,
      ),
    ),
  ).generate();
}

Uri _androidSdkRoot() {
  final path =
      Platform.environment['ANDROID_SDK_ROOT'] ??
      Platform.environment['ANDROID_HOME'];
  if (path == null) throw StateError('Set ANDROID_SDK_ROOT or ANDROID_HOME.');
  return Uri.directory(path);
}
