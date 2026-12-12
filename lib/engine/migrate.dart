import 'models.dart';

/// Walks a saved document forward to [currentSchemaVersion].
///
/// v1 stored night dates and access points under older names.
/// v2 added mark lifecycle fields.
/// v3 added tuner thresholds, the action log, and the lookup cache.
/// A document newer than this app is returned unchanged so the caller can
/// keep it locked instead of rewriting it.
Map<String, dynamic> migrateDocument(Map<String, dynamic> raw) {
  final incoming = asInt(raw['schemaVersion'], 1);
  if (incoming > currentSchemaVersion) {
    return Map<String, dynamic>.from(raw);
  }
  var doc = Map<String, dynamic>.from(raw);
  var version = incoming;
  if (version < 2) {
    doc = _v1toV2(doc);
    version = 2;
  }
  if (version < 3) {
    doc = _v2toV3(doc);
    version = 3;
  }
  doc['schemaVersion'] = version;
  return doc;
}

Map<String, dynamic> _v1toV2(Map<String, dynamic> doc) {
  final places = <Map<String, dynamic>>[];
  for (final item in _maps(doc['places'])) {
    final place = Map<String, dynamic>.from(item);
    place['supportDays'] = _strings(place['nights'] ?? place['supportDays']);
    place.remove('nights');
    place.putIfAbsent('askCount', () => 0);
    place.putIfAbsent('undoCount', () => 0);
    place.putIfAbsent('successCount', () => 0);
    place.putIfAbsent('manualDays', () => <String>[]);
    place.putIfAbsent('dwellRequiredSec', () => 120);
    place.putIfAbsent('silenceStyle', () => 'silent');
    place.putIfAbsent('status', () => 'shadow');
    places.add(place);
  }
  final radios = <Map<String, dynamic>>[];
  final source = doc['bssids'] ?? doc['radios'];
  for (final item in _maps(source)) {
    final radio = Map<String, dynamic>.from(item);
    radio.putIfAbsent('klass', () => 'unknown');
    radios.add(radio);
  }
  final next = Map<String, dynamic>.from(doc);
  next['schemaVersion'] = 2;
  next['places'] = places;
  next['radios'] = radios;
  next.remove('bssids');
  return next;
}

Map<String, dynamic> _v2toV3(Map<String, dynamic> doc) {
  final places = <Map<String, dynamic>>[];
  for (final item in _maps(doc['places'])) {
    final place = Map<String, dynamic>.from(item);
    final samples = place['samples'];
    if (samples is! List || samples.isEmpty) {
      if (place['lat'] != null && place['lon'] != null) {
        place['samples'] = [
          {'lat': place['lat'], 'lon': place['lon']},
        ];
      }
    }
    place.putIfAbsent('supportDays', () => <String>[]);
    place.putIfAbsent('bssids', () => <String>[]);
    place.putIfAbsent('manualDays', () => <String>[]);
    places.add(place);
  }
  final next = Map<String, dynamic>.from(doc);
  next['schemaVersion'] = 3;
  next['places'] = places;
  next.putIfAbsent('thresholds', () => <String, dynamic>{});
  next.putIfAbsent('tuneStreaks', () => <String, dynamic>{});
  next.putIfAbsent('lookupCache', () => <String, dynamic>{});
  next.putIfAbsent('actions', () => <dynamic>[]);
  next.putIfAbsent('log', () => <String>[]);
  next.putIfAbsent('promptResults', () => <String>[]);
  next.putIfAbsent('quietHourMarks', () => <String>[]);
  next.putIfAbsent('blockedUntil', () => <String, dynamic>{});
  next.putIfAbsent('budgetDay', () => '');
  next.putIfAbsent('confirmsToday', () => 0);
  next.putIfAbsent('regionSignature', () => '');
  return next;
}

List<Map<String, dynamic>> _maps(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
}

List<String> _strings(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => '$item').toList();
}

int asInt(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double asDouble(Object? value, double fallback) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}
