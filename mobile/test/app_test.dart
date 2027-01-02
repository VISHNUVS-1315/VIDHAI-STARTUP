import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valanji/core/scene.dart';
import 'package:valanji/core/strings.dart';
import 'package:latlong2/latlong.dart';
import 'package:valanji/data/crops.dart';
import 'package:valanji/data/geo.dart';
import 'package:valanji/data/models.dart';
import 'package:valanji/data/money.dart';
import 'package:valanji/data/store.dart';
import 'package:valanji/data/weather.dart';
import 'package:valanji/main.dart';
import 'package:valanji/screens/home.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    lang.value = 'ta';
    animate.value = false; // an endless animation never settles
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

  test('money is exact; unsold harvest is not revenue', () {
    expect(parseFixed('0.1', 2)! + parseFixed('0.2', 2)!, 30);
    expect(parseFixed('1.005', 2), isNull);
    expect(parseFixed('-1', 2), isNull);
    expect(formatFixed(-5, 2), '-0.05');
    Entry e(String kind, {int? amount, int? received, int? quantity}) => Entry(
        id: kind,
        farmId: 'f',
        kind: kind,
        date: '2027-01-01',
        category: 'seeds',
        amount: amount,
        received: received,
        quantity: quantity);
    final s = Summary([
      e('expense', amount: 100000),
      e('harvest', quantity: 500000), // 500 kg
      e('sale', amount: 150000, received: 100000, quantity: 100000),
    ]);
    expect((s.spent, s.revenue, s.net, s.pending), (100000, 150000, 50000, 50000));
    expect(s.costPerKg, 200);
    expect(Summary([]).costPerKg, isNull);
  });

  test('local store edits a record instead of duplicating it', () async {
    const first = Entry(
        id: 'e1', farmId: 'f1', kind: 'expense', date: '2027-01-01',
        category: 'seeds', amount: 100);
    await LocalStore().saveEntry(first);
    await LocalStore().saveEntry(first);
    expect((await LocalStore().entries('f1')).single.amount, 100);
  });

  test('field area from map corners', () {
    // about 100 m x 100 m at 11°N
    final area = polygonArea(const [
      LatLng(11, 78),
      LatLng(11, 78.000915),
      LatLng(11.000898, 78.000915),
      LatLng(11.000898, 78),
    ]);
    expect(area, closeTo(10000, 100));
    expect(polygonArea(const [LatLng(11, 78), LatLng(11, 79)]), 0);
  });

  test('crop search', () {
    expect(allCrops.length, greaterThan(200));
    expect(allCrops.toSet().length, allCrops.length);
    expect(allCrops.every((c) => c.length <= 40), isTrue);
    expect(findCrops('tom'), contains('tomato'));
  });

  testWidgets('onboarding saves profile and farm, then shows home',
      (tester) async {
    // no network in tests
    final weather = WeatherService(
        client: MockClient((_) async => http.Response('{}', 200)));
    await tester.pumpWidget(ValanjiApp(
        home: () => Home(store: LocalStore(), weather: weather)));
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
    expect(find.text('Add task'), findsNothing);
    for (final tab in ['Home', 'Farms', 'AI', 'Tools', 'Account']) {
      expect(find.text(tab), findsWidgets);
    }
    // home: no farm picker or money, and the task card opens a full page
    expect(find.text('Money'), findsNothing);
    await tester.tap(find.text("Today's task"));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Farms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Well garden'));
    await tester.pumpAndSettle();
    expect(find.text('Add crop', skipOffstage: false), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // press and hold offers to remove the farm
    await tester.longPress(find.text('Well garden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    for (final tab in ['AI', 'Tools', 'Account']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect((await LocalStore().farms()).single.name, 'Well garden');
  });
}
