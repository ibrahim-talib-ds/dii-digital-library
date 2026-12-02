import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dii_library/core/breakpoints.dart';

void main() {
  Future<void> pumpAtWidth(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            final label = DiiBreakpoints.isPhone(context)
                ? 'phone'
                : DiiBreakpoints.isTablet(context)
                ? 'tablet'
                : 'desktop';
            return Text('$label:${DiiBreakpoints.gridCols(context)}');
          },
        ),
      ),
    );
  }

  testWidgets('phone breakpoint uses a compact two-column layout', (
    tester,
  ) async {
    await pumpAtWidth(tester, 390);
    expect(find.text('phone:2'), findsOneWidget);
  });

  testWidgets('tablet breakpoint uses a four-column layout', (tester) async {
    await pumpAtWidth(tester, 768);
    expect(find.text('tablet:4'), findsOneWidget);
  });

  testWidgets('desktop breakpoint uses a six-column layout', (tester) async {
    await pumpAtWidth(tester, 1440);
    expect(find.text('desktop:6'), findsOneWidget);
  });
}
