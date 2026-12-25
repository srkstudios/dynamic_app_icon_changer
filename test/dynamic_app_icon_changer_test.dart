import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer.dart';
import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer_platform_interface.dart';
import 'package:dynamic_app_icon_changer/src/ffi/dynamic_app_icon_changer_ffi.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockDynamicAppIconChangerPlatform
    with MockPlatformInterfaceMixin
    implements DynamicAppIconChangerPlatform {
  @override
  Future<bool> supportsAlternateIcons() => Future.value(true);

  @override
  Future<String?> getAlternateIconName() => Future.value('TestIcon');

  @override
  Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands,
    bool relaunch = false,
  }) async {}

  @override
  Future<void> setBadgeNumber(int count) async {}

  @override
  Future<int> getBadgeNumber() => Future.value(42);

  @override
  Future<void> registerProtectedComponents(
    List<ProtectedComponent> components,
  ) async {}

  @override
  Future<void> scheduleAlternateIcon(
    String iconName, {
    DateTime? startAt,
    required DateTime endAt,
    List<String>? blacklistedBrands,
  }) async {}

  @override
  Future<void> cancelScheduledIcon({bool resetToDefault = true}) async {}

  @override
  Future<ScheduleInfo?> getActiveSchedule() => Future.value(null);
}

/// Mock platform whose mutating methods fail with a [PlatformException],
/// mimicking a real method-channel error.
class ThrowingMockPlatform extends MockDynamicAppIconChangerPlatform {
  @override
  Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands,
    bool relaunch = false,
  }) {
    throw PlatformException(
      code: 'ICON_NOT_FOUND',
      message: 'No alias named X',
    );
  }

  @override
  Future<void> scheduleAlternateIcon(
    String iconName, {
    DateTime? startAt,
    required DateTime endAt,
    List<String>? blacklistedBrands,
  }) {
    throw PlatformException(code: 'SCHEDULE_FAILED', message: 'boom');
  }
}

/// Remembers the icon; [skip] mimics a blacklisted Android device.
class _StatefulPlatform extends MockDynamicAppIconChangerPlatform {
  _StatefulPlatform({this.skip = false});

  final bool skip;
  String? icon;
  int reads = 0;

  @override
  Future<String?> getAlternateIconName() async {
    reads++;
    return icon;
  }

  @override
  Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands,
    bool relaunch = false,
  }) async {
    if (!skip) icon = iconName;
  }
}

void main() {
  final DynamicAppIconChangerPlatform initialPlatform =
      DynamicAppIconChangerPlatform.instance;

  test('unregistered platform reports UNSUPPORTED_PLATFORM', () async {
    // No Dart plugin registrant runs in unit tests, so the placeholder is used.
    DynamicAppIconChangerPlatform.instance = initialPlatform;
    await expectLater(
      DynamicAppIconChanger.supportsAlternateIcons,
      throwsA(
        isA<DynamicIconException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_PLATFORM',
        ),
      ),
    );
  });

  group('FFI error decoding', () {
    test('splits CODE and message on the first newline', () {
      final e = DynamicAppIconChangerFfi.parseNativeError(
        'ICON_NOT_FOUND\nNo icon\nnamed X',
      );
      expect(e.code, 'ICON_NOT_FOUND');
      expect(e.message, 'No icon\nnamed X');
    });

    test('uses the whole string as code when there is no message', () {
      final e = DynamicAppIconChangerFfi.parseNativeError('UNAVAILABLE');
      expect(e.code, 'UNAVAILABLE');
      expect(e.message, 'UNAVAILABLE');
    });
  });

  group('DynamicAppIconChanger', () {
    late MockDynamicAppIconChangerPlatform fakePlatform;

    setUp(() {
      fakePlatform = MockDynamicAppIconChangerPlatform();
      DynamicAppIconChangerPlatform.instance = fakePlatform;
    });

    test('supportsAlternateIcons returns true', () async {
      expect(await DynamicAppIconChanger.supportsAlternateIcons, true);
    });

    test('alternateIconName returns mock value', () async {
      expect(await DynamicAppIconChanger.alternateIconName, 'TestIcon');
    });

    test('setAlternateIconName completes without error', () async {
      await DynamicAppIconChanger.setAlternateIconName('TestIcon');
    });

    test(
      'setAlternateIconName with blacklist completes without error',
      () async {
        await DynamicAppIconChanger.setAlternateIconName(
          'TestIcon',
          blacklistedBrands: ['samsung'],
        );
      },
    );

    test('setBadgeNumber completes without error', () async {
      await DynamicAppIconChanger.setBadgeNumber(5);
    });

    test('badgeNumber returns mock value', () async {
      expect(await DynamicAppIconChanger.badgeNumber, 42);
    });

    test('registerProtectedComponents completes without error', () async {
      await DynamicAppIconChanger.registerProtectedComponents([
        const ProtectedComponent(
          className: 'com.example.SomeReceiver',
          desiredState: ComponentState.enabled,
        ),
      ]);
    });

    test('registerProtectedComponents with empty list completes', () async {
      await DynamicAppIconChanger.registerProtectedComponents([]);
    });

    test('registerProtectedComponents with multiple components', () async {
      await DynamicAppIconChanger.registerProtectedComponents([
        const ProtectedComponent(
          className: 'com.moengage.pushbase.activities.PushTracker',
          desiredState: ComponentState.enabled,
        ),
        const ProtectedComponent(
          className: 'com.example.SomeService',
          desiredState: ComponentState.disabled,
        ),
        const ProtectedComponent(
          className: 'com.example.DefaultReceiver',
          desiredState: ComponentState.defaultState,
        ),
      ]);
    });
  });

  group('scheduleAlternateIcon validation', () {
    setUp(() {
      DynamicAppIconChangerPlatform.instance =
          MockDynamicAppIconChangerPlatform();
    });

    test('throws INVALID_SCHEDULE when endAt is in the past', () async {
      await expectLater(
        DynamicAppIconChanger.scheduleAlternateIcon(
          'IconBlue',
          endAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
        throwsA(
          isA<DynamicIconException>().having(
            (e) => e.code,
            'code',
            'INVALID_SCHEDULE',
          ),
        ),
      );
    });

    test('throws INVALID_SCHEDULE when endAt is before startAt', () async {
      final start = DateTime.now().add(const Duration(days: 2));
      final end = DateTime.now().add(const Duration(days: 1));
      await expectLater(
        DynamicAppIconChanger.scheduleAlternateIcon(
          'IconBlue',
          startAt: start,
          endAt: end,
        ),
        throwsA(
          isA<DynamicIconException>().having(
            (e) => e.code,
            'code',
            'INVALID_SCHEDULE',
          ),
        ),
      );
    });

    test('accepts a valid future window', () async {
      await DynamicAppIconChanger.scheduleAlternateIcon(
        'IconBlue',
        startAt: DateTime.now().add(const Duration(hours: 1)),
        endAt: DateTime.now().add(const Duration(hours: 2)),
      );
    });
  });

  group('PlatformException wrapping', () {
    setUp(() {
      DynamicAppIconChangerPlatform.instance = ThrowingMockPlatform();
    });

    test('setAlternateIconName preserves the platform error code', () async {
      await expectLater(
        DynamicAppIconChanger.setAlternateIconName('Missing'),
        throwsA(
          isA<DynamicIconException>()
              .having((e) => e.code, 'code', 'ICON_NOT_FOUND')
              .having((e) => e.message, 'message', 'No alias named X'),
        ),
      );
    });

    test('scheduleAlternateIcon preserves the platform error code', () async {
      await expectLater(
        DynamicAppIconChanger.scheduleAlternateIcon(
          'IconBlue',
          endAt: DateTime.now().add(const Duration(hours: 1)),
        ),
        throwsA(
          isA<DynamicIconException>().having(
            (e) => e.code,
            'code',
            'SCHEDULE_FAILED',
          ),
        ),
      );
    });
  });

  group('onLog', () {
    final original = DynamicAppIconChangerPlatform.instance;
    late List<DynamicIconLog> logs;

    setUp(() {
      logs = [];
      DynamicAppIconChanger.onLog = logs.add;
    });

    tearDown(() {
      DynamicAppIconChanger.onLog = null;
      DynamicAppIconChangerPlatform.instance = original;
    });

    test('reports the real before and after icon', () async {
      DynamicAppIconChangerPlatform.instance = _StatefulPlatform();
      await DynamicAppIconChanger.setAlternateIconName('IconBlue');
      await DynamicAppIconChanger.setAlternateIconName('IconBlue');
      await DynamicAppIconChanger.setAlternateIconName(null);
      expect(logs.map((l) => '${l.title}: ${l.message}'), [
        'Icon changed: Default \u2192 IconBlue',
        'Icon already active: IconBlue',
        'Icon changed: IconBlue \u2192 Default',
      ]);
    });

    test('warns when a blacklisted device skips the change', () async {
      DynamicAppIconChangerPlatform.instance = _StatefulPlatform(skip: true);
      await DynamicAppIconChanger.setAlternateIconName(
        'IconBlue',
        blacklistedBrands: ['brand'],
      );
      await DynamicAppIconChanger.scheduleAlternateIcon(
        'IconBlue',
        endAt: DateTime.now().add(const Duration(hours: 1)),
        blacklistedBrands: ['brand'],
      );
      expect(logs.map((l) => l.title), [
        'Icon not changed',
        'Icon not scheduled',
      ]);
      expect(logs.map((l) => l.level).toSet(), {DynamicIconLogLevel.warning});
    });

    test('logs a failure once, with its code, and still throws', () async {
      DynamicAppIconChangerPlatform.instance = _StatefulPlatform();
      await expectLater(
        DynamicAppIconChanger.scheduleAlternateIcon(
          'IconBlue',
          endAt: DateTime(2000),
        ),
        throwsA(isA<DynamicIconException>()),
      );
      expect(logs.single.level, DynamicIconLogLevel.error);
      expect(logs.single.code, 'INVALID_SCHEDULE');
      expect(logs.single.fix, isNotNull);
    });

    test('a throwing logger does not break the call', () async {
      final platform = _StatefulPlatform();
      DynamicAppIconChangerPlatform.instance = platform;
      DynamicAppIconChanger.onLog = (_) => throw StateError('broken');
      await DynamicAppIconChanger.setAlternateIconName('IconBlue');
      expect(platform.icon, 'IconBlue');
    });

    test('does no extra native reads when off', () async {
      final platform = _StatefulPlatform();
      DynamicAppIconChangerPlatform.instance = platform;
      DynamicAppIconChanger.onLog = null;
      await DynamicAppIconChanger.setAlternateIconName('IconBlue');
      expect(platform.reads, 0);
    });

    DynamicIconLog entry(DynamicIconLogLevel level) => DynamicIconLog(
      level: level,
      title: 'Icon change failed',
      code: 'ICON_NOT_FOUND',
      message: 'word ' * 30,
      fix: 'add it',
      platform: 'Android',
      time: DateTime(2026, 1, 2, 3, 4, 5),
    );
    final ansi = RegExp('\x1B\\[[0-9;]*m');

    test('box contains every part and wraps long text', () {
      final box = entry(DynamicIconLogLevel.error).toBox();
      final lines = box.split('\n');
      expect(lines.first, endsWith(' ERROR'));
      expect(lines.first.length, 60);
      expect(lines.last.length, 60);
      expect(lines.every((l) => l.length <= 60), isTrue);
      expect(box, contains('ICON_NOT_FOUND'));
      expect(box, contains('\u{1F527} Fix: add it'));
      expect(box, contains('Android \u00b7 03:04:05'));
    });

    test('box title has an emoji for its level', () {
      const emojis = {
        DynamicIconLogLevel.info: '\u2705',
        DynamicIconLogLevel.warning: '\u26A0\uFE0F',
        DynamicIconLogLevel.error: '\u274C',
      };
      emojis.forEach((level, emoji) {
        expect(
          entry(level).toBox().split('\n')[1],
          '\u2502 $emoji Icon change failed',
        );
      });
    });

    test('coloured box uses the colour of its level', () {
      const tints = {
        DynamicIconLogLevel.info: 32,
        DynamicIconLogLevel.warning: 33,
        DynamicIconLogLevel.error: 31,
      };
      tints.forEach((level, tint) {
        final lines = entry(level).toBox(color: true).split('\n');
        final open = '\x1B[${tint}m';
        expect(lines.first, startsWith('$open\u250C'));
        expect(lines.last, startsWith('$open\u2514'));
        final body = lines.sublist(1, lines.length - 1);
        expect(body.every((l) => l.startsWith('$open\u2502\x1B[0m ')), isTrue);
        // The text after each bar, wrapped lines included, has the tint too.
        final text = body.map((l) => l.substring('$open\u2502\x1B[0m '.length));
        expect(text.first, startsWith('\x1B[1;${tint}m'));
        expect(text.last, startsWith('\x1B[2;${tint}mAndroid'));
        expect(
          text.skip(1).take(text.length - 2),
          everyElement(startsWith(open)),
        );
        expect(text.where((l) => l.contains('word')).length, greaterThan(1));
        expect(lines.every((l) => l.endsWith('\x1B[0m')), isTrue);
      });
    });

    test('colour adds nothing but ANSI codes', () {
      for (final level in DynamicIconLogLevel.values) {
        final log = entry(level);
        expect(log.toBox(color: true).replaceAll(ansi, ''), log.toBox());
        expect(log.toBox(), isNot(contains('\x1B')));
        expect(log.toString(), isNot(contains('\x1B')));
      }
    });

    test('a failed icon change is titled after the call', () async {
      DynamicAppIconChangerPlatform.instance = ThrowingMockPlatform();
      await expectLater(
        DynamicAppIconChanger.setAlternateIconName('Missing'),
        throwsA(isA<DynamicIconException>()),
      );
      expect(logs.single.title, 'Icon change failed');
    });
  });

  group('DynamicIconLogs', () {
    final originalPrint = debugPrint;
    late List<String?> printed;
    final log = DynamicIconLog(
      level: DynamicIconLogLevel.info,
      title: 'Icon changed',
      platform: 'Android',
      time: DateTime(2026),
    );

    setUp(() {
      printed = [];
      debugPrint = (String? message, {int? wrapWidth}) => printed.add(message);
    });

    tearDown(() {
      debugPrint = originalPrint;
      debugDefaultTargetPlatformOverride = null;
    });

    test('boxed is coloured on Android, plain is not', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      DynamicIconLogs.boxed(log);
      DynamicIconLogs.plain(log);
      expect(printed, [log.toBox(color: true), log.toBox()]);
    });

    test('boxed is plain on iOS', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      DynamicIconLogs.boxed(log);
      expect(printed, [log.toBox()]);
    });
  });

  group('ScheduleInfo', () {
    test('fromMap parses a full schedule', () {
      final info = ScheduleInfo.fromMap({
        'iconName': 'IconBlue',
        'startAtMillis': 1000,
        'endAtMillis': 2000,
        'isActive': true,
      });
      expect(info.iconName, 'IconBlue');
      expect(info.startAt, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(info.endAt, DateTime.fromMillisecondsSinceEpoch(2000));
      expect(info.isActive, true);
    });

    test('fromMap handles a null startAtMillis', () {
      final info = ScheduleInfo.fromMap({
        'iconName': 'IconGreen',
        'startAtMillis': null,
        'endAtMillis': 5000,
        'isActive': false,
      });
      expect(info.startAt, isNull);
      expect(info.endAt, DateTime.fromMillisecondsSinceEpoch(5000));
      expect(info.isActive, false);
    });
  });

  group('extra error mapping', () {
    test('every getter is wrapped too', () async {
      DynamicAppIconChangerPlatform.instance = _GetterThrowingPlatform();
      await expectLater(
        DynamicAppIconChanger.alternateIconName,
        throwsA(
          isA<DynamicIconException>()
              .having((e) => e.code, 'code', 'READ_FAILED')
              .having((e) => e.details, 'details', 42),
        ),
      );
      await expectLater(
        DynamicAppIconChanger.badgeNumber,
        throwsA(
          isA<DynamicIconException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_PLATFORM',
          ),
        ),
      );
    });
  });

  group('value semantics', () {
    test('ScheduleInfo fromMap/toMap round-trip', () {
      final info = ScheduleInfo(
        iconName: 'IconChristmas',
        startAt: DateTime.fromMillisecondsSinceEpoch(1000),
        endAt: DateTime.fromMillisecondsSinceEpoch(2000),
        isActive: true,
      );
      expect(ScheduleInfo.fromMap(info.toMap()), info);
    });

    test('ProtectedComponent equality', () {
      const a = ProtectedComponent(
        className: 'x.Y',
        desiredState: ComponentState.enabled,
      );
      const b = ProtectedComponent(
        className: 'x.Y',
        desiredState: ComponentState.enabled,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('DynamicIconException', () {
    test('toString includes code when present', () {
      final e = DynamicIconException('test error', code: 'ICON_NOT_FOUND');
      expect(e.toString(), 'DynamicIconException(ICON_NOT_FOUND): test error');
    });

    test('toString omits code when null', () {
      final e = DynamicIconException('test error');
      expect(e.toString(), 'DynamicIconException: test error');
    });
  });

  group('ProtectedComponent', () {
    test('toMap serialises correctly for enabled state', () {
      const component = ProtectedComponent(
        className: 'com.example.MyReceiver',
        desiredState: ComponentState.enabled,
      );
      expect(component.toMap(), {
        'className': 'com.example.MyReceiver',
        'desiredState': 'enabled',
      });
    });

    test('toMap serialises correctly for disabled state', () {
      const component = ProtectedComponent(
        className: 'com.example.MyReceiver',
        desiredState: ComponentState.disabled,
      );
      expect(component.toMap(), {
        'className': 'com.example.MyReceiver',
        'desiredState': 'disabled',
      });
    });

    test('toMap serialises correctly for defaultState', () {
      const component = ProtectedComponent(
        className: 'com.example.MyReceiver',
        desiredState: ComponentState.defaultState,
      );
      expect(component.toMap(), {
        'className': 'com.example.MyReceiver',
        'desiredState': 'defaultState',
      });
    });
  });

  group('ComponentState', () {
    test('has all expected values', () {
      expect(ComponentState.values, hasLength(3));
      expect(ComponentState.values, contains(ComponentState.enabled));
      expect(ComponentState.values, contains(ComponentState.disabled));
      expect(ComponentState.values, contains(ComponentState.defaultState));
    });
  });
}

class _GetterThrowingPlatform extends MockDynamicAppIconChangerPlatform {
  @override
  Future<String?> getAlternateIconName() =>
      Future.error(PlatformException(code: 'READ_FAILED', details: 42));

  @override
  Future<int> getBadgeNumber() =>
      Future.error(MissingPluginException('no impl'));
}
