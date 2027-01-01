import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valanji/core/strings.dart';
import 'package:valanji/data/models.dart';
import 'package:valanji/data/store.dart';
import 'package:valanji/main.dart';
import 'package:valanji/screens/home.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    lang.value = 'ta';
  });

  test('ids are valid and unique', () {
    final uuid = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    expect(newId(), matches(uuid));
    expect(newId(), isNot(newId()));
  });

  test('local store persists, and removing a farm removes its tasks', () async {
    const farm = Farm(id: 'f1', name: 'North', area: 50, areaUnit: 'cent');
    await LocalStore().addFarm(farm);
    await LocalStore().addFarm(farm); // a retry must not duplicate
    await LocalStore().addTask(FarmTask(
        id: 't1', farmId: 'f1', title: 'Check', due: DateTime(2027)));
    expect((await LocalStore().farms()).single.area, 50);
    expect((await LocalStore().tasks('f1')).length, 1);
    await LocalStore().removeFarm('f1');
    expect(await LocalStore().tasks('f1'), isEmpty);
  });

  testWidgets('onboarding saves profile and farm, then shows home',
      (tester) async {
    await tester.pumpWidget(ValanjiApp(home: () => Home(store: LocalStore())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    Future<void> next() async {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    await next(); // language -> about you
    await next(); // name is required, so we stay
    expect(find.text('Please fill this'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Vishnu');
    await next(); // -> farm
    await tester.enterText(find.byType(TextFormField).first, 'Well garden');
    await next(); // -> method
    await next(); // -> review
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Vishnu'), findsOneWidget);
    expect(find.text('What to do today'), findsOneWidget);
    expect((await LocalStore().farms()).single.name, 'Well garden');
  });
}
