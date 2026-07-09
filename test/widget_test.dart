import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_run/curtain/roost_pill.dart';

void main() {
  testWidgets('RoostPill renders its label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RoostPill(
              label: 'Play',
              onTap: () {},
              width: 200,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Play'), findsOneWidget);
  });
}
