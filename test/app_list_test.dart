import 'package:android_apps/core/config/app_controller.dart';
import 'package:android_apps/main.dart';
import 'package:android_apps/shared/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('list layout, no pager when everything fits on one page',
      (tester) async {
    await tester.pumpWidget(
        WhiteLabelApp(controller: AppController()..start('roobae')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deals').last);
    await tester.pumpAndSettle();
    // roobae uses the list layout; sample data is less than one page,
    // so there is nothing more to load.
    expect(find.byType(ProductTile), findsWidgets);
    expect(find.byType(ProductCard), findsNothing);
    expect(find.text('Next'), findsNothing);
  });
}
