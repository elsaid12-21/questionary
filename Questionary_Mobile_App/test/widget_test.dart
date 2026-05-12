import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:questionary_mobile_app/main.dart';

void main() {
  testWidgets('App boots and renders without throwing', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: QuestionaryApp()),
    );
    // First frame should mount without errors. We only pump once to avoid
    // waiting on the auth bootstrap timer.
    expect(find.byType(WidgetsApp), findsOneWidget);
  });
}
