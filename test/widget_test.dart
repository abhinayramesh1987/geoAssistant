import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manage_mobile/app/engine_controller.dart';
import 'package:manage_mobile/engine/engine.dart';
import 'package:manage_mobile/engine/models.dart';
import 'package:manage_mobile/persist/state_store.dart';
import 'package:manage_mobile/ui/shell.dart';

import 'support/script.dart';

Future<EngineController> _pump(WidgetTester tester, EngineController controller) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ManageApp(controller: controller));
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('yes marks home and no leaves the prompt', (tester) async {
    final script = Script()..nights(4);
    final store = MemoryStore();
    await store.save(script.state);
    final clock = script.state.pending!.createdAt;
    final controller = EngineController(store: MemoryStore(raw: store.raw), clock: () => clock);
    await _pump(tester, controller);

    expect(find.text('Mark this as home?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('decide-yes')));
    await tester.pumpAndSettle();

    expect(find.text('Mark this as home?'), findsNothing);
    expect(find.text('Home'), findsWidgets);
    expect(controller.state.places.single.status, MarkStatus.marked);
    await tester.tap(find.text('Places'));
    await tester.pumpAndSettle();
    expect(find.text('Marked'), findsOneWidget);
  });

  testWidgets('no leaves the place unmarked', (tester) async {
    final script = Script()..nights(4);
    final store = MemoryStore();
    await store.save(script.state);
    final controller = EngineController(
      store: MemoryStore(raw: store.raw),
      clock: () => script.state.pending!.createdAt,
    );
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('decide-no')));
    await tester.pumpAndSettle();
    expect(find.text('Mark this as home?'), findsNothing);
    expect(controller.state.places.single.status, MarkStatus.rejected);
    await tester.tap(find.text('Places'));
    await tester.pumpAndSettle();
    expect(find.text('Skipped'), findsOneWidget);
  });

  testWidgets('later keeps the place in learning and a newer save stays paused', (tester) async {
    final script = Script()..nights(4);
    final store = MemoryStore();
    await store.save(script.state);
    final controller = EngineController(
      store: MemoryStore(raw: store.raw),
      clock: () => script.state.pending!.createdAt,
    );
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('decide-later')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Places'));
    await tester.pumpAndSettle();
    expect(find.text('Not now'), findsOneWidget);

    const newer = '{"schemaVersion":4,"places":[{"id":"home-1","kind":"home","lat":12.9,"lon":77.5,"status":"marked","label":"Home"}]}';
    final locked = MemoryStore(raw: newer);
    final paused = EngineController(store: locked, clock: () => DateTime(2026, 1, 6));
    await _pump(tester, paused);
    expect(paused.state.safeMode, isTrue);
    expect(find.text('Paused'), findsOneWidget);
    expect(locked.raw, newer);
  });

  testWidgets('a street boundary offers one Wi-Fi button', (tester) async {
    final start = DateTime(2026, 6, 1, 9);
    final script = Script()..enable(at: start, panels: true);
    script
      ..still(start, 10, 10, speed: 2)
      ..still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    final store = MemoryStore();
    await store.save(script.state);
    final controller = EngineController(
      store: MemoryStore(raw: store.raw),
      clock: () => script.state.pending!.createdAt,
    );
    await _pump(tester, controller);

    expect(find.text('Turn off Wi-Fi?'), findsOneWidget);
    expect(find.text('Yes'), findsNothing);
    await tester.tap(find.byKey(const Key('decide-step')));
    await tester.pumpAndSettle();
    expect(controller.state.pending, isNull);
    expect(controller.lastEffects.whereType<OpenWifiPanel>(), isNotEmpty);
  });
}
