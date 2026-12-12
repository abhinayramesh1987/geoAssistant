import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:manage_mobile/engine/codec.dart';
import 'package:manage_mobile/engine/engine.dart';
import 'package:manage_mobile/engine/migrate.dart';
import 'package:manage_mobile/engine/models.dart';
import 'package:manage_mobile/engine/view_state.dart';
import 'package:manage_mobile/persist/state_store.dart';

import '../support/script.dart';

void main() {
  const v1 = '''
{
  "schemaVersion": 1,
  "betaFlag": true,
  "places": [
    {
      "id": "home-1",
      "kind": "home",
      "lat": 12.97,
      "lon": 77.59,
      "radiusM": 80,
      "status": "marked",
      "label": "Home",
      "nights": ["2026-01-01", "2026-01-02", "2026-01-03", "2026-01-04"]
    }
  ],
  "bssids": [
    {"bssid": "aa:bb", "points": [{"lat": 12.97, "lon": 77.59}]}
  ]
}
''';

  test('v1 and v2 documents migrate without dropping places', () async {
    final store = MemoryStore(raw: v1);
    final state = await store.load();
    expect(state.schemaVersion, currentSchemaVersion);
    expect(state.places.single.status, MarkStatus.marked);
    expect(state.places.single.supportDays, hasLength(4));
    expect(state.places.single.radiusM, 80);
    expect(state.radios.single.bssid, 'aa:bb');
    expect(state.extensions['betaFlag'], isTrue);

    await store.save(state);
    final saved = jsonDecode(store.raw!) as Map<String, dynamic>;
    expect(saved['schemaVersion'], 3);
    expect(saved['betaFlag'], isTrue);
    expect(jsonEncode(saved), isNot(contains('nights')));
    expect((saved['places'] as List).single['supportDays'], hasLength(4));

    final again = await MemoryStore(raw: store.raw).load();
    expect(again.places.single.id, 'home-1');
    again.lat = 12.97;
    again.lon = 77.59;
    expect(buildToday(again).title, 'Home');

    final migrated = migrateDocument(jsonDecode(v1) as Map<String, dynamic>);
    final twice = migrateDocument(migrated);
    expect(twice['schemaVersion'], migrated['schemaVersion']);
    expect((twice['places'] as List).single['id'], 'home-1');
  });

  test('a v2 document receives tuner fields and keeps the mark', () async {
    const raw = '''
{"schemaVersion":2,"places":[{"id":"base-1","kind":"base","lat":13.0,"lon":77.6,"radiusM":60,"status":"marked","label":"Studio","supportDays":["2026-02-02","2026-02-03","2026-02-04"],"askCount":1}],"radios":[]}
''';
    final state = await MemoryStore(raw: raw).load();
    expect(state.thresholds.homeNights, 4);
    expect(state.places.single.kind, PlaceKind.base);
    expect(state.places.single.samples, isNotEmpty);
    expect(state.tuneStreaks, isEmpty);
  });

  test('a newer document stays locked and a corrupt one is quarantined', () async {
    const newer = '{"schemaVersion":4,"mystery":1,"places":[{"id":"home-1","kind":"home","lat":12.9,"lon":77.5,"status":"marked","label":"Home"}]}';
    final store = MemoryStore(raw: newer);
    final state = await store.load();
    expect(state.safeMode, isTrue);
    expect(state.persistLocked, isTrue);
    expect(state.places.single.label, 'Home');

    final script = Script()..state = state;
    script.nights(4);
    expect(script.effects, isEmpty);
    expect(script.state.places.single.status, MarkStatus.marked);
    await store.save(script.state);
    expect(store.raw, newer);

    final broken = MemoryStore(raw: '{');
    final fresh = await broken.load();
    expect(fresh.places, isEmpty);
    expect(broken.corruptCopy, '{');
    expect(broken.raw, isNull);

    final missing = MemoryStore(raw: '{"schemaVersion":1,"places":[{"id":"x","kind":"home"}]}');
    final recovered = await missing.load();
    expect(recovered.places, isEmpty);
    expect(missing.corruptCopy, contains('"id":"x"'));
  });

  test('an unknown older kind is kept and the chain still runs', () async {
    const raw = '{"schemaVersion":1,"places":[{"id":"x","kind":"spaceship","lat":1,"lon":2,"status":"shadow"}]}';
    final state = await MemoryStore(raw: raw).load();
    expect(state.places.single.kind, PlaceKind.other);
    expect(state.safeMode, isFalse);
  });

  test('round trip keeps a pending question workable', () async {
    final script = Script()..nights(4);
    final store = MemoryStore();
    await store.save(script.state);
    final loaded = await MemoryStore(raw: store.raw).load();
    final resumed = Script()..state = loaded;
    final pending = resumed.state.pending!;
    resumed.send(UserDecision(at: pending.createdAt, noticeId: pending.id, decision: Decision.yes));
    expect(resumed.place(PlaceKind.home)?.status, MarkStatus.marked);
    final encoded = encodeState(resumed.state);
    final decoded = decodeState(encoded);
    expect(decoded.places.single.status, MarkStatus.marked);
    expect(decoded.schemaVersion, currentSchemaVersion);
  });
}
