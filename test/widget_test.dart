import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_run/screens/loading_screen.dart';

void main() {
  testWidgets('Loading screen shows the Loading label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoadingScreen()));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Loading'), findsOneWidget);
  });
}
