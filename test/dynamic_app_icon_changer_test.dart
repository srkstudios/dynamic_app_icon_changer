import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer.dart';
import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer_platform_interface.dart';
import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockDynamicAppIconChangerPlatform
    with MockPlatformInterfaceMixin
    implements DynamicAppIconChangerPlatform {
  /// When set, [setAlternateIconName] throws this instead of completing.
  Exception? setIconError;

  @override
  Future<bool> supportsAlternateIcons() => Future.value(true);

  @override
  Future<String?> getAlternateIconName() => Future.value('TestIcon');

  @override
  Future<void> setAlternateIconName(String? iconName,
      {List<String>? blacklistedBrands, bool relaunch = false}) async {
    if (setIconError != null) throw setIconError!;
  }

  @override
  Future<void> setBadgeNumber(int count) async {}

  @override
  Future<int> getBadgeNumber() => Future.value(42);

  @override
  Future<void> registerProtectedComponents(
      List<ProtectedComponent> components) async {}

  @override
  Future<void> scheduleAlternateIcon(String iconName,
      {DateTime? startAt,
      required DateTime endAt,
      List<String>? blacklistedBrands}) async {}

  @override
  Future<void> cancelScheduledIcon({bool resetToDefault = true}) async {}

  @override
  Future<ScheduleInfo?> getActiveSchedule() => Future.value(null);
}

void main() {
  final DynamicAppIconChangerPlatform initialPlatform =
      DynamicAppIconChangerPlatform.instance;

  test('MethodChannelDynamicAppIconChanger is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelDynamicAppIconChanger>());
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

    test('setAlternateIconName with blacklist completes without error',
        () async {
      await DynamicAppIconChanger.setAlternateIconName('TestIcon',
          blacklistedBrands: ['samsung']);
    });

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

  group('error mapping', () {
    late MockDynamicAppIconChangerPlatform fakePlatform;

    setUp(() {
      fakePlatform = MockDynamicAppIconChangerPlatform();
      DynamicAppIconChangerPlatform.instance = fakePlatform;
    });

    test('PlatformException keeps native code, message and details', () {
      fakePlatform.setIconError = PlatformException(
        code: 'ICON_CHANGE_FAILED',
        message: 'alias not found',
        details: 'Blue',
      );
      expect(
        DynamicAppIconChanger.setAlternateIconName('Blue'),
        throwsA(isA<DynamicIconException>()
            .having((e) => e.code, 'code', 'ICON_CHANGE_FAILED')
            .having((e) => e.message, 'message', 'alias not found')
            .having((e) => e.details, 'details', 'Blue')),
      );
    });

    test('MissingPluginException maps to UNSUPPORTED_PLATFORM', () {
      fakePlatform.setIconError = MissingPluginException('nope');
      expect(
        DynamicAppIconChanger.setAlternateIconName('Blue'),
        throwsA(isA<DynamicIconException>()
            .having((e) => e.code, 'code', 'UNSUPPORTED_PLATFORM')),
      );
    });

    test('scheduleAlternateIcon rejects endAt in the past', () {
      expect(
        DynamicAppIconChanger.scheduleAlternateIcon(
          'Blue',
          endAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
        throwsA(isA<DynamicIconException>()
            .having((e) => e.code, 'code', 'INVALID_SCHEDULE')),
      );
    });

    test('scheduleAlternateIcon rejects endAt before startAt', () {
      final now = DateTime.now();
      expect(
        DynamicAppIconChanger.scheduleAlternateIcon(
          'Blue',
          startAt: now.add(const Duration(days: 3)),
          endAt: now.add(const Duration(days: 2)),
        ),
        throwsA(isA<DynamicIconException>()
            .having((e) => e.code, 'code', 'INVALID_SCHEDULE')),
      );
    });
  });

  group('ScheduleInfo', () {
    test('fromMap/toMap round-trip', () {
      final info = ScheduleInfo(
        iconName: 'IconChristmas',
        startAt: DateTime.fromMillisecondsSinceEpoch(1000),
        endAt: DateTime.fromMillisecondsSinceEpoch(2000),
        isActive: true,
      );
      expect(ScheduleInfo.fromMap(info.toMap()), info);
    });

    test('fromMap handles null startAt', () {
      final info = ScheduleInfo.fromMap(const {
        'iconName': 'Blue',
        'startAtMillis': null,
        'endAtMillis': 5000,
        'isActive': false,
      });
      expect(info.startAt, isNull);
      expect(info.endAt.millisecondsSinceEpoch, 5000);
    });
  });

  group('DynamicIconException', () {
    test('toString includes code when present', () {
      final e =
          DynamicIconException('test error', code: 'ICON_NOT_FOUND');
      expect(e.toString(),
          'DynamicIconException(ICON_NOT_FOUND): test error');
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

  group('ProtectedComponent equality', () {
    test('equal when fields match', () {
      const a = ProtectedComponent(
          className: 'x.Y', desiredState: ComponentState.enabled);
      const b = ProtectedComponent(
          className: 'x.Y', desiredState: ComponentState.enabled);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('ComponentState', () {
    test('has all expected values', () {
      expect(ComponentState.values, hasLength(3));
      expect(ComponentState.values,
          contains(ComponentState.enabled));
      expect(ComponentState.values,
          contains(ComponentState.disabled));
      expect(ComponentState.values,
          contains(ComponentState.defaultState));
    });
  });
}
