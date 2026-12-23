import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:canteengo/main.dart';

void main() {
  testWidgets('CanteenGo app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify splash screen or app loads without error
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
