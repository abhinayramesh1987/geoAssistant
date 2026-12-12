import 'package:flutter_test/flutter_test.dart';
import 'package:manage_mobile/engine/engine.dart';
import 'package:manage_mobile/engine/geo.dart';
import 'package:manage_mobile/engine/models.dart';

import '../support/script.dart';

void main() {
  const lat = 12.9716;
  const lon = 77.5946;

  test('confirmation budget, cooldown, and a final stop', () {
    final script = Script()..enable(at: DateTime(2026, 3, 1, 8), silent: true);
    final first = NearbyPlace(id: 'temple-a', name: 'Temple A', lat: lat, lon: lon, kind: QuietKind.worship);
    final secondPlace = shifted(lat, lon, 900);
    final second = NearbyPlace(
      id: 'temple-b',
      name: 'Temple B',
      lat: secondPlace.lat,
      lon: secondPlace.lon,
      kind: QuietKind.worship,
    );
    _quietVisit(script, DateTime(2026, 3, 1, 11), lat, lon, first);
    _quietVisit(script, DateTime(2026, 3, 1, 16), second.lat, second.lon, second);
    _quietVisit(script, DateTime(2026, 3, 2, 11), lat, lon, first);
    expect(script.state.pending?.title, 'Keep the phone quiet here?');
    final firstAsk = script.state.pending!;
    script.send(UserDecision(at: firstAsk.createdAt, noticeId: firstAsk.id, decision: Decision.yes));
    _quietVisit(script, DateTime(2026, 3, 2, 16), second.lat, second.lon, second);
    expect(script.state.pending, isNull, reason: 'the daily confirm slot is already used');

    _quietVisit(script, DateTime(2026, 3, 3, 11), second.lat, second.lon, second);
    expect(script.state.pending?.body, contains('Temple B'));
    final ask = script.state.pending!;
    script.send(UserDecision(at: ask.createdAt.add(const Duration(minutes: 1)), noticeId: ask.id, decision: Decision.later));
    expect(script.state.places.where((place) => place.mapPlaceId == 'temple-b').single.status, MarkStatus.cooling);

    final tooSoon = ask.createdAt.add(const Duration(days: 14)).subtract(const Duration(minutes: 1));
    _quietVisit(script, tooSoon.subtract(const Duration(seconds: 120)), second.lat, second.lon, second);
    expect(script.state.pending, isNull);

    final reopen = ask.createdAt.add(const Duration(days: 14));
    _quietVisit(script, DateTime(reopen.year, reopen.month, reopen.day, 12), second.lat, second.lon, second);
    expect(script.state.pending?.body, contains('Temple B'));
    final again = script.state.pending!;
    script.send(UserDecision(at: again.createdAt, noticeId: again.id, decision: Decision.later));
    expect(script.state.places.where((place) => place.mapPlaceId == 'temple-b').single.status, MarkStatus.dormant);

    final muchLater = again.createdAt.add(const Duration(days: 20));
    _quietVisit(script, DateTime(muchLater.year, muchLater.month, muchLater.day, 12), second.lat, second.lon, second);
    expect(script.state.pending, isNull);
  });

  test('an ignored prompt expires at 30 minutes and a tap at that moment still counts', () {
    final script = Script()..nights(4);
    final pending = script.state.pending!;
    script.still(pending.createdAt.add(const Duration(minutes: 29)), lat, lon);
    expect(script.state.pending?.id, pending.id);

    final exact = Script()..nights(4);
    final open = exact.state.pending!;
    exact.send(UserDecision(at: open.expiresAt, noticeId: open.id, decision: Decision.yes));
    expect(exact.place(PlaceKind.home)?.status, MarkStatus.marked);

    final ignored = Script()..nights(4);
    final notice = ignored.state.pending!;
    ignored.still(notice.expiresAt, lat, lon);
    expect(ignored.state.pending, isNull);
    expect(ignored.place(PlaceKind.home)?.status, MarkStatus.cooling);
  });

  test('no rejects a place and later nights do not ask again', () {
    final script = Script()..nights(4);
    final notice = script.state.pending!;
    script.send(UserDecision(at: notice.createdAt, noticeId: 'other', decision: Decision.yes));
    expect(script.state.pending?.id, notice.id);

    script.send(UserDecision(at: notice.createdAt, noticeId: notice.id, decision: Decision.no));
    expect(script.place(PlaceKind.home)?.status, MarkStatus.rejected);
    script.nights(2, firstMorning: DateTime(2026, 1, 12, 8, 30));
    expect(script.state.pending, isNull);
  });

  test('leaving retracts the question for the rest of the day', () {
    final script = Script();
    final second = DateTime(2026, 2, 2, 11);
    final temple = NearbyPlace(id: 'temple-1', name: 'Sri Temple', lat: lat, lon: lon, kind: QuietKind.worship);
    _quietVisit(script, second, lat, lon, temple);
    _quietVisit(script, second.add(const Duration(days: 1)), lat, lon, temple);
    expect(script.state.pending?.title, 'Keep the phone quiet here?');
    final away = shifted(lat, lon, 200);
    script.still(second.add(const Duration(days: 1, minutes: 5)), away.lat, away.lon, speed: 2);
    expect(script.state.pending, isNull);
    expect(script.place(PlaceKind.silence)?.askCount, 0);

    _quietVisit(script, second.add(const Duration(days: 1, hours: 3)), lat, lon, temple);
    expect(script.state.pending, isNull);

    _quietVisit(script, second.add(const Duration(days: 2)), lat, lon, temple);
    expect(script.state.pending?.title, 'Keep the phone quiet here?');
  });

  test('silence waits for accuracy, dwell, a second visit, then restores and suspends', () {
    final script = Script()..enable(at: DateTime(2026, 2, 1, 8), silent: true);
    final start = DateTime(2026, 2, 1, 11);
    final temple = NearbyPlace(id: 'temple-1', name: 'Sri Temple', lat: lat, lon: lon, kind: QuietKind.worship);
    script
      ..still(start, lat, lon, accuracy: 40.1)
      ..still(start.add(const Duration(seconds: 120)), lat, lon, accuracy: 40.1);
    expect(script.of<RequestPlaceLookup>(), isEmpty);

    final good = Script()..enable(at: start, silent: true);
    good
      ..still(start, lat, lon, accuracy: 40)
      ..still(start.add(const Duration(seconds: 119)), lat, lon, accuracy: 80);
    expect(good.of<RequestPlaceLookup>(), isEmpty);
    good.still(start.add(const Duration(seconds: 120)), lat, lon, accuracy: 80);
    expect(good.of<RequestPlaceLookup>(), hasLength(1));
    good.send(PlacesFound(at: start.add(const Duration(seconds: 120)), lat: lat, lon: lon, places: [temple]));
    expect(good.state.pending, isNull);
    expect(good.place(PlaceKind.silence)?.supportDays, hasLength(1));

    final next = start.add(const Duration(days: 1));
    _quietVisit(good, next, lat, lon, temple);
    expect(good.of<RequestPlaceLookup>(), isEmpty);
    expect(good.state.pending?.body, contains('Sri Temple'));
    final ask = good.state.pending!;
    good.send(UserDecision(at: ask.createdAt, noticeId: ask.id, decision: Decision.yes));
    expect(good.place(PlaceKind.silence)?.status, MarkStatus.marked);
    expect(good.state.posture.ringer, RingerMode.silent);
    expect(good.of<ApplyPosture>().single.applyRinger, isTrue);
    expect(good.of<ShowNotice>().where((effect) => effect.notice.title == 'Phone is quiet'), hasLength(1));

    final away = shifted(lat, lon, 200);
    good.still(next.add(const Duration(minutes: 8)), away.lat, away.lon, speed: 2);
    expect(good.state.posture.ringer, RingerMode.normal);
    expect(good.of<ShowNotice>().map((effect) => effect.notice.title), contains('Ringing again'));

    final third = next.add(const Duration(days: 1));
    _quietVisit(good, third, lat, lon, temple);
    expect(good.state.pending?.kind, isNot(NoticeKind.confirm));
    expect(good.state.silenceApplied, isTrue);
    good.send(UserUndo(third.add(const Duration(minutes: 2))));
    expect(good.place(PlaceKind.silence)?.undoCount, 1);
    expect(good.place(PlaceKind.silence)?.status, MarkStatus.marked);

    final fourth = third.add(const Duration(days: 1));
    _quietVisit(good, fourth, lat, lon, temple);
    good.send(UserUndo(fourth.add(const Duration(minutes: 3))));
    expect(good.place(PlaceKind.silence)?.status, MarkStatus.suspended);
    expect(good.of<ShowNotice>().map((effect) => effect.notice.title), contains('I will stop changing the phone here'));

    good.send(UserUndo(fourth.add(const Duration(minutes: 3, milliseconds: 1))));
    expect(good.place(PlaceKind.silence)?.undoCount, 2);

    final fifth = fourth.add(const Duration(days: 1));
    _quietVisit(good, fifth, lat, lon, temple);
    expect(good.state.silenceApplied, isFalse);
  });

  test('speed at 8 km/h never looks up a quiet place and a cinema waits 10 minutes', () {
    final start = DateTime(2026, 2, 3, 15);
    final driving = Script()
      ..still(start, lat, lon, speed: 8 / 3.6)
      ..still(start.add(const Duration(seconds: 120)), lat, lon, speed: 8 / 3.6);
    expect(driving.of<RequestPlaceLookup>(), isEmpty);

    final cinema = NearbyPlace(id: 'cinema-1', name: 'Plaza', lat: lat, lon: lon, kind: QuietKind.cinema);
    final script = Script()
      ..still(start, lat, lon)
      ..still(start.add(const Duration(seconds: 120)), lat, lon);
    script.send(PlacesFound(at: start.add(const Duration(seconds: 120)), lat: lat, lon: lon, places: [cinema]));
    expect(script.place(PlaceKind.silence), isNull);
    script.still(start.add(const Duration(seconds: 599)), lat, lon);
    expect(script.place(PlaceKind.silence), isNull);
    script.still(start.add(const Duration(seconds: 600)), lat, lon);
    expect(script.place(PlaceKind.silence)?.supportDays, hasLength(1));
  });

  test('the nearer quiet place wins and a hospital uses vibrate', () {
    final start = DateTime(2026, 2, 4, 12);
    final far = shifted(lat, lon, 50);
    final script = Script()
      ..still(start, lat, lon)
      ..still(start.add(const Duration(seconds: 120)), lat, lon);
    script.send(
      PlacesFound(
        at: start.add(const Duration(seconds: 120)),
        lat: lat,
        lon: lon,
        places: [
          NearbyPlace(id: 'mall', name: 'Mall', lat: lat, lon: lon, kind: null),
          NearbyPlace(id: 'office', name: 'Secretariat', lat: far.lat, lon: far.lon, kind: QuietKind.civic),
          NearbyPlace(id: 'temple', name: 'Sri Temple', lat: lat, lon: lon, kind: QuietKind.worship),
        ],
      ),
    );
    expect(script.place(PlaceKind.silence)?.label, 'Sri Temple');

    final hospitalAt = shifted(lat, lon, 30);
    final clinic = Script()
      ..enable(at: start, silent: true)
      ..still(start, hospitalAt.lat, hospitalAt.lon)
      ..still(start.add(const Duration(seconds: 120)), hospitalAt.lat, hospitalAt.lon);
    clinic.send(
      PlacesFound(
        at: start.add(const Duration(seconds: 120)),
        lat: hospitalAt.lat,
        lon: hospitalAt.lon,
        places: [
          NearbyPlace(
            id: 'hospital-1',
            name: 'City Hospital',
            lat: hospitalAt.lat,
            lon: hospitalAt.lon,
            kind: QuietKind.hospital,
          ),
        ],
      ),
    );
    final later = start.add(const Duration(days: 1));
    _quietVisit(
      clinic,
      later,
      hospitalAt.lat,
      hospitalAt.lon,
      NearbyPlace(
        id: 'hospital-1',
        name: 'City Hospital',
        lat: hospitalAt.lat,
        lon: hospitalAt.lon,
        kind: QuietKind.hospital,
      ),
    );
    final ask = clinic.state.pending!;
    clinic.send(UserDecision(at: ask.createdAt, noticeId: ask.id, decision: Decision.yes));
    expect(clinic.state.posture.ringer, RingerMode.vibrate);
  });

  test('a portable hotspot and an unknown network block street changes', () {
    final start = DateTime(2026, 3, 4, 9);
    final script = Script()..enable(at: start, wifi: true);
    script.still(start, 10, 10, speed: 2);
    script.send(WifiSample(at: start.add(const Duration(seconds: 5)), associated: true, bssid: 'hot', lat: 10, lon: 10));
    script.still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    expect(script.state.posture.frozen, isTrue);
    expect(script.of<ApplyPosture>().where((effect) => effect.applyWifi), isEmpty);

    for (var i = 0; i < 3; i++) {
      final point = shifted(10, 10, i * 1000);
      script.send(
        WifiSample(
          at: start.add(Duration(seconds: 50 + i)),
          associated: true,
          bssid: 'hot',
          lat: point.lat,
          lon: point.lon,
        ),
      );
    }
    expect(script.state.radios.single.klass, 'mobile');
    script.still(start.add(const Duration(minutes: 2)), 10, 10, speed: 2);
    expect(script.of<ApplyPosture>().where((effect) => effect.applyWifi), isEmpty);

    script.send(WifiSample(at: start.add(const Duration(minutes: 3)), associated: false));
    expect(script.state.posture.frozen, isFalse);
    expect(script.of<ApplyPosture>().single.posture.wifi, RadioDesire.off);
  });

  test('bluetooth in use and a fixed network keep wifi on', () {
    final start = DateTime(2026, 3, 5, 9);
    final script = Script()..enable(at: start, wifi: true);
    script.send(BluetoothSample(at: start, audioOrCarConnected: true));
    script
      ..still(start, 10, 10, speed: 2)
      ..still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    expect(script.state.posture.wifi, isNot(RadioDesire.off));

    final cafe = Script()..enable(at: start, wifi: true);
    for (var i = 0; i < 3; i++) {
      cafe.send(
        WifiSample(
          at: start.add(Duration(seconds: i)),
          associated: true,
          bssid: 'cafe',
          lat: 10,
          lon: 10,
        ),
      );
    }
    expect(cafe.state.radios.single.klass, 'fixed');
    cafe
      ..still(start.add(const Duration(seconds: 10)), 10, 10, speed: 2)
      ..still(start.add(const Duration(seconds: 55)), 10, 10, speed: 2);
    expect(cafe.state.posture.wifi, isNot(RadioDesire.off));
  });

  test('home wifi is requested inside the approach and by a known router', () {
    final script = Script()..nights(4);
    final notice = script.state.pending!;
    script.send(UserDecision(at: notice.createdAt, noticeId: notice.id, decision: Decision.yes));
    expect(script.of<WatchRegions>(), isNotEmpty);
    expect(script.of<WatchRegions>().single.regions.single.radiusM, greaterThanOrEqualTo(300));

    final home = script.place(PlaceKind.home)!;
    final edge = shifted(home.lat, home.lon, 300);
    final outside = shifted(home.lat, home.lon, 360);
    expect(distanceMeters(home.lat, home.lon, edge.lat, edge.lon), lessThanOrEqualTo(300));
    expect(distanceMeters(home.lat, home.lon, outside.lat, outside.lon), greaterThan(300));

    final arrival = notice.createdAt.add(const Duration(hours: 5));
    script.still(arrival, edge.lat, edge.lon);
    expect(script.state.pending?.title, 'Turn on Wi-Fi?');
    final wifiAsk = script.state.pending!;
    script.still(wifiAsk.createdAt.add(const Duration(minutes: 1)), edge.lat, edge.lon);
    expect(script.state.pending?.id, wifiAsk.id);

    script.send(UserDecision(at: wifiAsk.createdAt.add(const Duration(minutes: 2)), noticeId: wifiAsk.id, decision: Decision.later));
    script.still(wifiAsk.createdAt.add(const Duration(days: 6)), edge.lat, edge.lon);
    expect(script.state.pending, isNull);
    script.still(wifiAsk.createdAt.add(const Duration(days: 7, hours: 1)), edge.lat, edge.lon);
    expect(script.state.pending?.title, 'Turn on Wi-Fi?');

    final toggled = Script()..enable(at: DateTime(2026, 1, 1, 8), wifi: true);
    toggled.nights(4);
    final mark = toggled.state.pending!;
    toggled.send(UserDecision(at: mark.createdAt, noticeId: mark.id, decision: Decision.yes));
    toggled.still(mark.createdAt.add(const Duration(hours: 5)), edge.lat, edge.lon);
    expect(toggled.of<ApplyPosture>().single.applyWifi, isTrue);
    toggled.still(mark.createdAt.add(const Duration(hours: 5, minutes: 1)), edge.lat, edge.lon);
    expect(toggled.of<ApplyPosture>(), isEmpty);

    for (var i = 0; i < 3; i++) {
      toggled.send(
        WifiSample(
          at: mark.createdAt.add(Duration(hours: 6, seconds: i)),
          associated: true,
          bssid: 'home-ap',
          lat: home.lat,
          lon: home.lon,
        ),
      );
    }
    expect(toggled.place(PlaceKind.home)?.bssids, contains('home-ap'));
    final distant = shifted(home.lat, home.lon, 2000);
    toggled
      ..still(mark.createdAt.add(const Duration(hours: 7)), distant.lat, distant.lon, speed: 2)
      ..still(mark.createdAt.add(const Duration(hours: 7, seconds: 45)), distant.lat, distant.lon, speed: 2);
    expect(toggled.state.posture.wifi, isNot(RadioDesire.off));
  });

  test('a move and a trip do not overwrite home', () {
    final script = Script()..nights(4);
    final notice = script.state.pending!;
    script.send(UserDecision(at: notice.createdAt, noticeId: notice.id, decision: Decision.yes));
    final moved = shifted(lat, lon, 600);
    script.nights(4, lat: moved.lat, lon: moved.lon, firstMorning: DateTime(2026, 2, 2, 8, 30));
    expect(script.state.pending?.title, 'Has home moved?');
    final move = script.state.pending!;
    script.send(UserDecision(at: move.createdAt, noticeId: move.id, decision: Decision.yes));
    final homes = script.state.places.where((place) => place.kind == PlaceKind.home).toList();
    expect(homes.where((place) => place.status == MarkStatus.marked), hasLength(1));
    expect(homes.where((place) => place.status == MarkStatus.rejected), isNotEmpty);

    final trip = Script()..nights(4);
    final homeAsk = trip.state.pending!;
    trip.send(UserDecision(at: homeAsk.createdAt, noticeId: homeAsk.id, decision: Decision.yes));
    final away = shifted(lat, lon, 25000);
    expect(distanceMeters(lat, lon, away.lat, away.lon), greaterThanOrEqualTo(20000));
    trip.nights(2, lat: away.lat, lon: away.lon, firstMorning: DateTime(2026, 2, 10, 8, 30));
    expect(trip.state.pending?.title, 'Mark this temporary base?');
    expect(trip.place(PlaceKind.home)?.status, MarkStatus.marked);
    final temporaryAsk = trip.state.pending!;
    trip.send(UserDecision(at: temporaryAsk.createdAt, noticeId: temporaryAsk.id, decision: Decision.yes));
    trip.nights(1, firstMorning: DateTime(2026, 2, 20, 8, 30));
    expect(trip.place(PlaceKind.temporary)?.status, MarkStatus.rejected);
    expect(trip.place(PlaceKind.home)?.status, MarkStatus.marked);
  });

  test('manual quiet hours block a confirm at that hour only', () {
    final script = Script()..nights(4);
    final notice = script.state.pending!;
    script.send(UserDecision(at: notice.createdAt, noticeId: notice.id, decision: Decision.yes));
    for (var i = 0; i < 3; i++) {
      final at = DateTime(2026, 1, 20 + i, 21);
      script.still(at, lat, lon);
      script.send(ManualRinger(at: at, mode: RingerMode.silent));
    }
    expect(script.state.thresholds.quietStartHour, 21);
    expect(script.state.thresholds.quietEndHour, 5);

    final temple = NearbyPlace(id: 'temple-9', name: 'Evening Temple', lat: lat, lon: lon, kind: QuietKind.worship);
    _quietVisit(script, DateTime(2026, 1, 24, 21), lat, lon, temple);
    _quietVisit(script, DateTime(2026, 1, 25, 21), lat, lon, temple);
    expect(script.state.pending, isNull);
    _quietVisit(script, DateTime(2026, 1, 26, 12), lat, lon, temple);
    expect(script.state.pending?.title, 'Keep the phone quiet here?');
  });

  test('three undo-heavy weeks lengthen the quiet dwell', () {
    final script = Script()..enable(at: DateTime(2026, 4, 1, 8), silent: true);
    for (var i = 0; i < 5; i++) {
      final day = DateTime(2026, 4, 1 + i, 11);
      final place = NearbyPlace(id: 'temple-$i', name: 'Temple $i', lat: lat + i * 0.02, lon: lon, kind: QuietKind.worship);
      _quietVisit(script, day, place.lat, place.lon, place);
      _quietVisit(script, day.add(const Duration(days: 1)), place.lat, place.lon, place);
      final ask = script.state.pending!;
      script.send(UserDecision(at: ask.createdAt, noticeId: ask.id, decision: Decision.yes));
      script.send(UserUndo(ask.createdAt.add(const Duration(minutes: 1))));
      final away = shifted(place.lat, place.lon, 300);
      script.still(ask.createdAt.add(const Duration(minutes: 6)), away.lat, away.lon, speed: 2);
    }
    expect(script.state.thresholds.silenceDwellSec, 120);
    script.send(AppResume(DateTime(2026, 4, 8, 8)));
    script.send(AppResume(DateTime(2026, 4, 15, 8)));
    expect(script.state.thresholds.silenceDwellSec, 120);
    script.send(AppResume(DateTime(2026, 4, 22, 8)));
    expect(script.state.thresholds.silenceDwellSec, 144);
  });

  test('a full week marks home, skips a hotspot, and learns a temple', () {
    final script = Script()..enable(at: DateTime(2026, 5, 1, 8), wifi: true, silent: true);
    script.nights(4, firstMorning: DateTime(2026, 5, 4, 8, 30));
    final homeAsk = script.state.pending!;
    script.send(UserDecision(at: homeAsk.createdAt, noticeId: homeAsk.id, decision: Decision.yes));

    final street = DateTime(2026, 5, 8, 9);
    for (var i = 0; i < 3; i++) {
      final point = shifted(lat, lon, 1500 + i * 800);
      script.send(
        WifiSample(
          at: street.add(Duration(seconds: i)),
          associated: true,
          bssid: 'pocket',
          lat: point.lat,
          lon: point.lon,
        ),
      );
    }
    script
      ..still(street.add(const Duration(minutes: 1)), shifted(lat, lon, 1500).lat, shifted(lat, lon, 1500).lon, speed: 2)
      ..still(street.add(const Duration(minutes: 2)), shifted(lat, lon, 1600).lat, shifted(lat, lon, 1600).lon, speed: 2);
    expect(script.of<ApplyPosture>().where((effect) => effect.posture.wifi == RadioDesire.off), isEmpty);

    final temple = NearbyPlace(id: 'week-temple', name: 'Sri Temple', lat: shifted(lat, lon, 2000).lat, lon: shifted(lat, lon, 2000).lon, kind: QuietKind.worship);
    _quietVisit(script, DateTime(2026, 5, 9, 11), temple.lat, temple.lon, temple);
    _quietVisit(script, DateTime(2026, 5, 10, 11), temple.lat, temple.lon, temple);
    expect(script.state.pending?.title, 'Keep the phone quiet here?');
  });

  test('street wifi is one tap when the phone cannot switch it', () {
    final start = DateTime(2026, 6, 1, 9);
    final plain = Script();
    plain.still(start, 10, 10, speed: 2);
    plain.still(start.add(const Duration(seconds: 44)), 10, 10, speed: 2);
    expect(plain.state.pending, isNull);
    plain.still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    expect(plain.state.pending?.title, 'Turn off Wi-Fi?');
    expect(plain.state.pending?.step, NoticeStep.none);
    final ask = plain.state.pending!;
    plain.send(UserDecision(at: ask.createdAt, noticeId: ask.id, decision: Decision.yes));
    expect(plain.of<OpenWifiPanel>(), isEmpty);

    final phone = Script()..enable(at: start, panels: true);
    phone
      ..still(start, 10, 10, speed: 2)
      ..still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    expect(phone.state.pending?.step, NoticeStep.wifi);
    expect(phone.state.pending?.body, 'One tap opens the Wi-Fi switch.');
    final notice = phone.state.pending!;
    phone.send(UserDecision(at: notice.createdAt, noticeId: notice.id, decision: Decision.yes));
    expect(phone.of<OpenWifiPanel>(), hasLength(1));

    final tapped = Script()..enable(at: start, panels: true);
    tapped
      ..still(start, 10, 10, speed: 2)
      ..still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    final once = tapped.state.pending!;
    tapped.send(UserDecision(at: once.createdAt, noticeId: once.id, decision: Decision.yes, panelOpened: true));
    expect(tapped.of<OpenWifiPanel>(), isEmpty);
    tapped.still(once.createdAt.add(const Duration(hours: 4)), 10, 10, speed: 2);
    expect(tapped.state.pending, isNull);

    final pocket = Script()..enable(at: start, panels: true);
    pocket.still(start, 10, 10, speed: 2);
    pocket.send(WifiSample(at: start.add(const Duration(seconds: 5)), associated: true, bssid: 'hot', lat: 10, lon: 10));
    pocket.still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    expect(pocket.state.posture.frozen, isTrue);
    expect(pocket.state.pending?.purpose, isNot(NoticePurpose.wifiOff));

    final buds = Script()..enable(at: start, panels: true);
    buds.send(BluetoothSample(at: start, audioOrCarConnected: true));
    buds
      ..still(start, 10, 10, speed: 2)
      ..still(start.add(const Duration(seconds: 45)), 10, 10, speed: 2);
    expect(buds.state.pending, isNull);
  });

  test('a marked quiet place asks once for permission, then does the ringer itself', () {
    final start = DateTime(2026, 6, 2, 11);
    final spot = shifted(lat, lon, 40);
    final temple = NearbyPlace(id: 'gate', name: 'Gate Temple', lat: spot.lat, lon: spot.lon, kind: QuietKind.worship);

    final iphone = Script();
    _quietVisit(iphone, start, spot.lat, spot.lon, temple);
    _quietVisit(iphone, start.add(const Duration(days: 1)), spot.lat, spot.lon, temple);
    expect(iphone.state.pending?.title, 'Keep the phone quiet here?');
    final mark = iphone.state.pending!;
    iphone.send(UserDecision(at: mark.createdAt, noticeId: mark.id, decision: Decision.yes));
    expect(iphone.state.pending?.title, 'Use the silent switch');
    final hint = iphone.state.pending!;
    iphone.send(UserDecision(at: hint.createdAt, noticeId: hint.id, decision: Decision.yes));
    expect(iphone.of<OpenNotificationPolicy>(), isEmpty);
    expect(iphone.state.posture.ringer, isNot(RingerMode.silent));

    final android = Script()..enable(at: start, requestSilent: true);
    _quietVisit(android, start, spot.lat, spot.lon, temple);
    _quietVisit(android, start.add(const Duration(days: 1)), spot.lat, spot.lon, temple);
    final ask = android.state.pending!;
    android.send(UserDecision(at: ask.createdAt, noticeId: ask.id, decision: Decision.yes));
    expect(android.state.pending?.title, 'Allow quiet mode');
    expect(android.state.pending?.step, NoticeStep.silentPermission);
    final allow = android.state.pending!;
    android.send(UserDecision(at: allow.createdAt, noticeId: allow.id, decision: Decision.yes));
    expect(android.of<OpenNotificationPolicy>(), hasLength(1));
    android.enable(at: allow.createdAt.add(const Duration(minutes: 1)), silent: true, requestSilent: true);
    expect(android.state.posture.ringer, RingerMode.silent);
  });
}

void _quietVisit(Script script, DateTime start, double lat, double lon, NearbyPlace place) {
  script
    ..still(start, lat, lon, accuracy: 15)
    ..still(start.add(const Duration(seconds: 120)), lat, lon, accuracy: 15);
  if (script.of<RequestPlaceLookup>().isNotEmpty || script.place(PlaceKind.silence)?.mapPlaceId == place.id) {
    script.send(PlacesFound(at: start.add(const Duration(seconds: 120)), lat: lat, lon: lon, places: [place]));
  }
}
