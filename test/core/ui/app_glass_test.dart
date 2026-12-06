import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({required bool highContrast, required Widget child}) =>
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (context, _) => MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(highContrast: highContrast),
          child: Scaffold(body: child),
        ),
      ),
    );

void main() {
  testWidgets('GlassSurface blurs normally', (tester) async {
    await tester.pumpWidget(
      _host(
        highContrast: false,
        child: GlassSurface(
          radius: BorderRadius.circular(20),
          child: const Text('x'),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('GlassSurface is solid in lite mode', (tester) async {
    await tester.pumpWidget(
      _host(
        highContrast: true,
        child: GlassSurface(
          radius: BorderRadius.circular(20),
          kind: GlassKind.bar,
          child: const Text('x'),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('x'), findsOneWidget);
  });

  testWidgets('BrandBackground stacks gradients, plain sand in lite mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        highContrast: false,
        child: const BrandBackground(child: Text('x')),
      ),
    );
    expect(find.byType(DecoratedBox), findsAtLeastNWidgets(3));
    await tester.pumpWidget(
      _host(highContrast: true, child: const BrandBackground(child: Text('x'))),
    );
    expect(find.byType(DecoratedBox), findsNothing);
  });

  test('saturation 1 is the identity matrix', () {
    final m = AppGlass.saturationMatrix(1);
    expect(m[0], closeTo(1, 1e-9));
    expect(m[6], closeTo(1, 1e-9));
    expect(m[1], closeTo(0, 1e-9));
  });
}
