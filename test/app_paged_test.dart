import 'package:android_apps/core/config/app_controller.dart';
import 'package:android_apps/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('app boots from config: home text, paged deals list',
      (tester) async {
    await tester.pumpWidget(
        WhiteLabelApp(controller: AppController()..start('deonus')));
    await tester.pumpAndSettle();
    expect(find.text("Welcome to Deonus"), findsOneWidget); // carousel slide 1

    await tester.tap(find.text('Deals').last);
    await tester.pumpAndSettle();
    // deonus.json uses pages mode
    await tester.dragUntilVisible(find.text('Next'),
        find.byType(CustomScrollView).last, const Offset(0, -300));
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Previous'), findsOneWidget);
    expect(find.text('Page 1'), findsOneWidget);
  });
}
