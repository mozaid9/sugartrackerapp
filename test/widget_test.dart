// This is a basic Flutter widget test.
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sugar_tracker/main.dart';

void main() {
  testWidgets('App builds smoke test', (WidgetTester tester) async {
    // Build your app.
   await tester.pumpWidget(const MyApp());

    // It should start showing 0.0 of 50.0 grams.
    expect(find.text('Total: 0.0 / 50.0 g'), findsOneWidget);
  });
}
