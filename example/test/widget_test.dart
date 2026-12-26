import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer_platform_interface.dart';
import 'package:dynamic_app_icon_changer_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePlatform extends DynamicAppIconChangerPlatform {
  @override
  Future<bool> supportsAlternateIcons() async => true;

  @override
  Future<String?> getAlternateIconName() async => 'IconBlue';
}

void main() {
  testWidgets('shows a ready status when the platform is supported', (
    tester,
  ) async {
    final original = DynamicAppIconChangerPlatform.instance;
    addTearDown(() => DynamicAppIconChangerPlatform.instance = original);
    DynamicAppIconChangerPlatform.instance = _FakePlatform();

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Ready. Supports alternate icons: true'),
      findsOneWidget,
    );
  });

  testWidgets('shows an error status when the platform is unsupported', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('Error loading state'), findsOneWidget);
  });
}
