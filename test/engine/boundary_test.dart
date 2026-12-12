import 'package:flutter_test/flutter_test.dart';
import 'package:manage_mobile/engine/engine.dart';
import 'package:manage_mobile/engine/geo.dart';
import 'package:manage_mobile/engine/models.dart';
import 'package:manage_mobile/engine/view_state.dart';

import '../support/script.dart';

void main() {
  const lat = 12.9716;
  const lon = 77.5946;

  test('percentile 90 uses the upper index and empty input is zero', () {
    expect(percentile90(const []), 0);
    expect(percentile90([10, 1, 2, 3, 4, 5, 6, 7, 8, 9]), 9);
  });

  test('night overlap counts the exact 3 hour boundary', () {
    final start = DateTime(2026, 1, 5, 23);
    expect(nightOverlap(start, DateTime(2026, 1, 6, 2)), const Duration(hours: 3));
    expect(nightOverlap(start, DateTime(2026, 1, 6, 1, 59)), const Duration(hours: 2, minutes: 59));
    expect(nightOverlap(DateTime(2026, 1, 6, 5), DateTime(2026, 1, 6, 8)), const Duration(hours: 3));
  });

  test('hotspot class sits on the observation and stddev boundaries', () {
    final thresholds = EngineState.initial().thresholds;
    expect(classifyStdDev(2, 0, thresholds), 'unknown');
    expect(classifyStdDev(3, 0, thresholds), 'fixed');
    expect(classifyStdDev(3, 60, thresholds), 'fixed');
    expect(classifyStdDev(3, 60.01, thresholds), 'unknown');
    expect(classifyStdDev(3, 199.99, thresholds), 'unknown');
    expect(classifyStdDev(3, 200, thresholds), 'mobile');
    expect(classifyStdDev(3, 800, thresholds), 'mobile');
  });

  test('quiet hours wrap midnight and stop on the end hour', () {
    final thresholds = EngineState.initial().thresholds
      ..quietStartHour = 21
      ..quietEndHour = 5;
    expect(inQuietHours(thresholds, DateTime(2026, 1, 6, 21)), isTrue);
    expect(inQuietHours(thresholds, DateTime(2026, 1, 6, 4)), isTrue);
    expect(inQuietHours(thresholds, DateTime(2026, 1, 6, 5)), isFalse);
    expect(inQuietHours(thresholds, DateTime(2026, 1, 6, 12)), isFalse);
  });

  test('a night under 3 hours does not count and exactly 3 hours does', () {
    final script = Script()
      ..still(DateTime(2026, 1, 5, 23), lat, lon)
      ..still(DateTime(2026, 1, 6, 1, 59), lat, lon);
    expect(script.state.places, isEmpty);

    final counted = Script()
      ..still(DateTime(2026, 1, 5, 23), lat, lon)
      ..still(DateTime(2026, 1, 6, 2), lat, lon);
    expect(counted.place(PlaceKind.home)?.supportDays, ['2026-01-06']);
    expect(counted.state.pending, isNull);
  });

  test('home radius clamps to 40 and 180', () {
    final script = Script()..nights(1);
    expect(script.place(PlaceKind.home)?.radiusM, 40);

    final wide = Script();
    wide.nights(1, lat: lat, lon: lon);
    final far = shifted(lat, lon, 350);
    wide.nights(1, lat: far.lat, lon: far.lon, firstMorning: DateTime(2026, 1, 8, 8, 30));
    expect(wide.place(PlaceKind.home)?.radiusM, 180);
  });

  test('home is asked on the 4th morning and not on the 3rd', () {
    final early = Script()..nights(3);
    expect(early.state.pending, isNull);
    expect(early.place(PlaceKind.home)?.supportDays, hasLength(3));

    final ready = Script()..nights(4);
    expect(ready.state.pending?.title, 'Mark this as home?');
    expect(ready.place(PlaceKind.home)?.askCount, 1);
    expect(ready.state.confirmsToday, 1);
  });

  test('home ask window opens at 08:00 and 18:00 and closes at 10:00 and 22:00', () {
    final morning = Script()..nights(3);
    expect(morning.state.pending, isNull);
    morning
      ..still(DateTime(2026, 1, 8, 23), lat, lon)
      ..still(DateTime(2026, 1, 9, 7, 59), lat, lon);
    expect(morning.place(PlaceKind.home)?.supportDays, hasLength(4));
    expect(morning.state.pending, isNull);
    morning.still(DateTime(2026, 1, 9, 8), lat, lon);
    expect(morning.state.pending?.title, 'Mark this as home?');

    final evening = Script()..nights(4, firstMorning: DateTime(2026, 1, 6, 10));
    expect(evening.state.pending, isNull);
    evening.still(DateTime(2026, 1, 9, 18), lat, lon);
    expect(evening.state.pending?.title, 'Mark this as home?');

    final late = Script()..nights(4, firstMorning: DateTime(2026, 1, 6, 21, 30));
    expect(late.state.pending?.title, 'Mark this as home?');
    final closed = Script()..nights(4, firstMorning: DateTime(2026, 1, 6, 22));
    expect(closed.state.pending, isNull);
  });

  test('speed at 1.5 starts moving and speed under 1 returns to still', () {
    final script = Script();
    final start = DateTime(2026, 3, 2, 9);
    script.still(start, lat, lon, speed: 0);
    expect(script.state.movingSince, isNull);
    expect(script.state.stillSince, start);

    script.still(start.add(const Duration(seconds: 10)), lat, lon, speed: 1.2);
    expect(script.state.movingSince, isNull);

    script.still(start.add(const Duration(seconds: 20)), lat, lon, speed: 1.5);
    expect(script.state.movingSince, start.add(const Duration(seconds: 20)));

    script.still(start.add(const Duration(seconds: 30)), lat, lon, speed: 1.2);
    expect(script.state.movingSince, start.add(const Duration(seconds: 20)));

    script.still(start.add(const Duration(seconds: 40)), lat, lon, speed: 0.9);
    expect(script.state.movingSince, isNull);
  });

  test('street wifi turns off at 45 seconds and not at 44', () {
    final script = Script()..enable(at: DateTime(2026, 3, 1, 9), wifi: true);
    final start = DateTime(2026, 3, 1, 9);
    script.still(start, 10, 10, speed: 2);
    script.still(start.add(const Duration(seconds: 44)), 10, 10, speed: 2);
    expect(script.of<ApplyPosture>(), isEmpty);

    script.still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    final applied = script.of<ApplyPosture>();
    expect(applied, hasLength(1));
    expect(applied.single.applyWifi, isTrue);
    expect(applied.single.posture.wifi, RadioDesire.off);
  });

  test('original state is left untouched', () {
    final script = Script();
    final original = script.state;
    script.nights(1);
    expect(identical(original, script.state), isFalse);
    expect(original.places, isEmpty);
  });

  test('today view names the marked place you are inside', () {
    final script = Script()..nights(4);
    script.send(UserDecision(at: script.state.pending!.createdAt, noticeId: script.state.pending!.id, decision: Decision.yes));
    expect(buildToday(script.state).title, 'Home');
    expect(buildToday(script.state).mood, Mood.home);

    final paused = script.state.clone()..safeMode = true;
    expect(buildToday(paused).title, 'Paused');
  });
}
