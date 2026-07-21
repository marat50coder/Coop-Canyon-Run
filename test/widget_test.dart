import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rungame/main.dart';

void main() {
  testWidgets('App builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const CoopCanyonApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
