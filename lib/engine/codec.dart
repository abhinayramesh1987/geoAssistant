import 'dart:convert';

import 'geo.dart';
import 'migrate.dart';
import 'models.dart';
import 'thresholds.dart';

class StateDocument {
  final EngineState? state;
  final String? corruptRaw;
  final bool leaveStoredRawUntouched;

  const StateDocument({
    this.state,
    this.corruptRaw,
    this.leaveStoredRawUntouched = false,
  });
}

const _knownKeys = {
  'schemaVersion',
  'safeMode',
  'persistLocked',
  'thresholds',
  'places',
  'radios',
  'visit',
  'movingSince',
  'stillSince',
  'lat',
  'lon',
  'posture',
  'applied',
  'pending',
  'budgetDay',
  'confirmsToday',
  'lastNoticeAt',
  'actions',
  'lookupCache',
  'tunerRanAt',
  'tuneStreaks',
  'log',
  'capabilities',
  'blockedUntil',
  'wifiAssociated',
  'connectedBssid',
  'bluetoothInUse',
  'regionSignature',
  'promptResults',
  'quietHourMarks',
  'ringerBeforeSilence',
  'silenceApplied',
  'activeSilencePlaceId',
  'extensions',
};

StateDocument decodeStored(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return StateDocument(state: EngineState.initial());
  }
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return StateDocument(corruptRaw: raw, state: EngineState.initial());
  }
  if (decoded is! Map) {
    return StateDocument(corruptRaw: raw, state: EngineState.initial());
  }
  final map = Map<String, dynamic>.from(decoded);
  final version = asInt(map['schemaVersion'], 1);
  if (version > currentSchemaVersion) {
    final state = _decodeLenient(map);
    state.schemaVersion = version;
    state.safeMode = true;
    state.persistLocked = true;
    return StateDocument(state: state, leaveStoredRawUntouched: true);
  }
  try {
    final migrated = migrateDocument(map);
    return StateDocument(state: decodeState(migrated));
  } catch (_) {
    return StateDocument(corruptRaw: raw, state: EngineState.initial());
  }
}

EngineState decodeState(Map<String, dynamic> json) {
  final state = EngineState(
    schemaVersion: currentSchemaVersion,
    safeMode: json['safeMode'] == true,
    persistLocked: json['persistLocked'] == true,
    thresholds: Thresholds.fromJson(_map(json['thresholds'])),
    places: _maps(json['places']).map(_placeFromJson).toList(),
    radios: _maps(json['radios']).map(_radioFromJson).toList(),
    visit: json['visit'] is Map ? _visitFromJson(_map(json['visit'])!) : null,
    movingSince: _time(json['movingSince']),
    stillSince: _time(json['stillSince']),
    lat: asDouble(json['lat'], 0),
    lon: asDouble(json['lon'], 0),
    posture: _posture(json['posture']),
    applied: _posture(json['applied']),
    pending: json['pending'] is Map ? _notice(_map(json['pending'])!) : null,
    budgetDay: '${json['budgetDay'] ?? ''}',
    confirmsToday: asInt(json['confirmsToday'], 0),
    lastNoticeAt: _time(json['lastNoticeAt']),
    actions: _maps(json['actions']).map(_action).toList(),
    lookupCache: _cache(json['lookupCache']),
    tunerRanAt: _time(json['tunerRanAt']),
    tuneStreaks: _intMap(json['tuneStreaks']),
    log: _strings(json['log']),
    capabilities: _capabilities(json['capabilities']),
    blockedUntil: _timeMap(json['blockedUntil']),
    wifiAssociated: json['wifiAssociated'] == true,
    connectedBssid: json['connectedBssid'] as String?,
    bluetoothInUse: json['bluetoothInUse'] == true,
    regionSignature: '${json['regionSignature'] ?? ''}',
    promptResults: _strings(json['promptResults']),
    quietHourMarks: _strings(json['quietHourMarks']),
    extensions: _extensions(json),
    ringerBeforeSilence: _ringer(json['ringerBeforeSilence']) ?? RingerMode.normal,
    silenceApplied: json['silenceApplied'] == true,
    activeSilencePlaceId: json['activeSilencePlaceId'] as String?,
  );
  return state;
}

Map<String, dynamic> encodeState(EngineState state) {
  final json = <String, dynamic>{
    ...state.extensions,
    'schemaVersion': currentSchemaVersion,
    'safeMode': state.safeMode,
    'persistLocked': state.persistLocked,
    'thresholds': state.thresholds.toJson(),
    'places': state.places.map(_placeToJson).toList(),
    'radios': state.radios.map(_radioToJson).toList(),
    'visit': state.visit == null ? null : _visitToJson(state.visit!),
    'movingSince': _millis(state.movingSince),
    'stillSince': _millis(state.stillSince),
    'lat': state.lat,
    'lon': state.lon,
    'posture': _postureToJson(state.posture),
    'applied': _postureToJson(state.applied),
    'pending': state.pending == null ? null : _noticeToJson(state.pending!),
    'budgetDay': state.budgetDay,
    'confirmsToday': state.confirmsToday,
    'lastNoticeAt': _millis(state.lastNoticeAt),
    'actions': state.actions.map(_actionToJson).toList(),
    'lookupCache': state.lookupCache.map(
      (key, value) => MapEntry(key, {
        'at': value.at.millisecondsSinceEpoch,
        'places': value.places.map((place) => place.toJson()).toList(),
      }),
    ),
    'tunerRanAt': _millis(state.tunerRanAt),
    'tuneStreaks': state.tuneStreaks,
    'log': state.log,
    'capabilities': {
      'canToggleWifi': state.capabilities.canToggleWifi,
      'canToggleBluetooth': state.capabilities.canToggleBluetooth,
      'canSetSilent': state.capabilities.canSetSilent,
      'offersPanels': state.capabilities.offersPanels,
      'canRequestSilent': state.capabilities.canRequestSilent,
    },
    'blockedUntil': state.blockedUntil.map(
      (key, value) => MapEntry(key, value.millisecondsSinceEpoch),
    ),
    'wifiAssociated': state.wifiAssociated,
    'connectedBssid': state.connectedBssid,
    'bluetoothInUse': state.bluetoothInUse,
    'regionSignature': state.regionSignature,
    'promptResults': state.promptResults,
    'quietHourMarks': state.quietHourMarks,
    'ringerBeforeSilence': state.ringerBeforeSilence.name,
    'silenceApplied': state.silenceApplied,
    'activeSilencePlaceId': state.activeSilencePlaceId,
  };
  return json;
}

EngineState _decodeLenient(Map<String, dynamic> json) {
  final places = <Place>[];
  for (final item in _maps(json['places'])) {
    try {
      places.add(_placeFromJson(item));
    } catch (_) {
      continue;
    }
  }
  final state = EngineState(places: places, extensions: _extensions(json));
  state.lat = asDouble(json['lat'], 0);
  state.lon = asDouble(json['lon'], 0);
  return state;
}

Place _placeFromJson(Map<String, dynamic> json) {
  if (json['lat'] == null || json['lon'] == null) {
    throw const FormatException('Place is missing a location');
  }
  return Place(
    id: '${json['id'] ?? ''}',
    kind: _kind(json['kind']) ?? PlaceKind.other,
    status: _status(json['status']) ?? MarkStatus.shadow,
    lat: asDouble(json['lat'], 0),
    lon: asDouble(json['lon'], 0),
    radiusM: asDouble(json['radiusM'], 40),
    supportDays: _strings(json['supportDays']),
    samples: _maps(json['samples']).map(LatLng.fromJson).toList(),
    askCount: asInt(json['askCount'], 0),
    lastAskedAt: _time(json['lastAskedAt']),
    cooldownUntil: _time(json['cooldownUntil']),
    mapPlaceId: json['mapPlaceId'] as String?,
    label: '${json['label'] ?? ''}',
    quietKind: _quiet(json['quietKind']),
    silenceStyle: _ringer(json['silenceStyle']) ?? RingerMode.silent,
    bssids: _strings(json['bssids']),
    undoCount: asInt(json['undoCount'], 0),
    successCount: asInt(json['successCount'], 0),
    restoreNotices: asInt(json['restoreNotices'], 0),
    manualDays: _strings(json['manualDays']),
    dwellRequiredSec: asInt(json['dwellRequiredSec'], 120),
    chargingSeen: json['chargingSeen'] == true,
    suspendNotified: json['suspendNotified'] == true,
    skipAskDay: json['skipAskDay'] as String?,
    lastSeenAt: _time(json['lastSeenAt']),
  );
}

Map<String, dynamic> _placeToJson(Place place) => {
  'id': place.id,
  'kind': place.kind.name,
  'status': place.status.name,
  'lat': place.lat,
  'lon': place.lon,
  'radiusM': place.radiusM,
  'supportDays': place.supportDays,
  'samples': place.samples.map((sample) => sample.toJson()).toList(),
  'askCount': place.askCount,
  'lastAskedAt': _millis(place.lastAskedAt),
  'cooldownUntil': _millis(place.cooldownUntil),
  'mapPlaceId': place.mapPlaceId,
  'label': place.label,
  'quietKind': place.quietKind?.name,
  'silenceStyle': place.silenceStyle.name,
  'bssids': place.bssids,
  'undoCount': place.undoCount,
  'successCount': place.successCount,
  'restoreNotices': place.restoreNotices,
  'manualDays': place.manualDays,
  'dwellRequiredSec': place.dwellRequiredSec,
  'chargingSeen': place.chargingSeen,
  'suspendNotified': place.suspendNotified,
  'skipAskDay': place.skipAskDay,
  'lastSeenAt': _millis(place.lastSeenAt),
};

RadioStat _radioFromJson(Map<String, dynamic> json) {
  return RadioStat(
    bssid: '${json['bssid'] ?? ''}',
    ssid: json['ssid'] as String?,
    points: _maps(json['points']).map(LatLng.fromJson).toList(),
    klass: '${json['klass'] ?? 'unknown'}',
  );
}

Map<String, dynamic> _radioToJson(RadioStat radio) => {
  'bssid': radio.bssid,
  'ssid': radio.ssid,
  'points': radio.points.map((point) => point.toJson()).toList(),
  'klass': radio.klass,
};

Visit _visitFromJson(Map<String, dynamic> json) {
  return Visit(
    id: '${json['id'] ?? ''}',
    started: _time(json['started']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    lastSample: _time(json['lastSample']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    lat: asDouble(json['lat'], 0),
    lon: asDouble(json['lon'], 0),
    accuracyM: asDouble(json['accuracyM'], 0),
    charging: json['charging'] == true,
    bssid: json['bssid'] as String?,
    lookupRequested: json['lookupRequested'] == true,
    visitCounted: json['visitCounted'] == true,
    manualCounted: json['manualCounted'] == true,
    waitingLonger: json['waitingLonger'] == true,
    creditedHome: json['creditedHome'] == true,
    creditedBase: json['creditedBase'] == true,
    maxSpeedMps: asDouble(json['maxSpeedMps'], 0),
    candidatePlaceId: json['candidatePlaceId'] as String?,
    pendingMapId: json['pendingMapId'] as String?,
    pendingName: json['pendingName'] as String?,
    pendingKind: _quiet(json['pendingKind']),
    pendingLat: asDouble(json['pendingLat'], 0),
    pendingLon: asDouble(json['pendingLon'], 0),
  );
}

Map<String, dynamic> _visitToJson(Visit visit) => {
  'id': visit.id,
  'started': visit.started.millisecondsSinceEpoch,
  'lastSample': visit.lastSample.millisecondsSinceEpoch,
  'lat': visit.lat,
  'lon': visit.lon,
  'accuracyM': visit.accuracyM,
  'charging': visit.charging,
  'bssid': visit.bssid,
  'lookupRequested': visit.lookupRequested,
  'visitCounted': visit.visitCounted,
  'manualCounted': visit.manualCounted,
  'waitingLonger': visit.waitingLonger,
  'creditedHome': visit.creditedHome,
  'creditedBase': visit.creditedBase,
  'maxSpeedMps': visit.maxSpeedMps,
  'candidatePlaceId': visit.candidatePlaceId,
  'pendingMapId': visit.pendingMapId,
  'pendingName': visit.pendingName,
  'pendingKind': visit.pendingKind?.name,
  'pendingLat': visit.pendingLat,
  'pendingLon': visit.pendingLon,
};

PendingNotice _notice(Map<String, dynamic> json) {
  return PendingNotice(
    id: '${json['id']}',
    kind: _noticeKind(json['kind']) ?? NoticeKind.done,
    purpose: _purpose(json['purpose']) ?? NoticePurpose.stopped,
    title: '${json['title'] ?? ''}',
    body: '${json['body'] ?? ''}',
    placeId: json['placeId'] as String?,
    dedupeKey: '${json['dedupeKey'] ?? ''}',
    createdAt: _time(json['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    expiresAt: _time(json['expiresAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    headsUp: json['headsUp'] == true,
    step: _byName(NoticeStep.values, json['step']) ?? NoticeStep.none,
  );
}

Map<String, dynamic> _noticeToJson(PendingNotice notice) => {
  'id': notice.id,
  'kind': notice.kind.name,
  'purpose': notice.purpose.name,
  'title': notice.title,
  'body': notice.body,
  'placeId': notice.placeId,
  'dedupeKey': notice.dedupeKey,
  'createdAt': notice.createdAt.millisecondsSinceEpoch,
  'expiresAt': notice.expiresAt.millisecondsSinceEpoch,
  'headsUp': notice.headsUp,
  'step': notice.step.name,
};

ActionRecord _action(Map<String, dynamic> json) {
  return ActionRecord(
    id: '${json['id'] ?? ''}',
    at: _time(json['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    placeId: '${json['placeId'] ?? ''}',
    action: '${json['action'] ?? ''}',
    undone: json['undone'] == true,
    previousRinger: _ringer(json['previousRinger']) ?? RingerMode.normal,
  );
}

Map<String, dynamic> _actionToJson(ActionRecord action) => {
  'id': action.id,
  'at': action.at.millisecondsSinceEpoch,
  'placeId': action.placeId,
  'action': action.action,
  'undone': action.undone,
  'previousRinger': action.previousRinger.name,
};

Posture _posture(Object? value) {
  final json = _map(value);
  if (json == null) return Posture();
  return Posture(
    ringer: _ringer(json['ringer']) ?? RingerMode.unchanged,
    wifi: _radio(json['wifi']) ?? RadioDesire.leave,
    bluetooth: _radio(json['bluetooth']) ?? RadioDesire.leave,
    frozen: json['frozen'] == true,
  );
}

Map<String, dynamic> _postureToJson(Posture posture) => {
  'ringer': posture.ringer.name,
  'wifi': posture.wifi.name,
  'bluetooth': posture.bluetooth.name,
  'frozen': posture.frozen,
};

DeviceCapabilities _capabilities(Object? value) {
  final json = _map(value);
  if (json == null) return DeviceCapabilities();
  return DeviceCapabilities(
    canToggleWifi: json['canToggleWifi'] == true,
    canToggleBluetooth: json['canToggleBluetooth'] == true,
    canSetSilent: json['canSetSilent'] == true,
    offersPanels: json['offersPanels'] == true,
    canRequestSilent: json['canRequestSilent'] == true,
  );
}

Map<String, CacheEntry> _cache(Object? value) {
  final json = _map(value);
  if (json == null) return {};
  final cache = <String, CacheEntry>{};
  json.forEach((key, entry) {
    final map = _map(entry);
    if (map == null) return;
    cache[key] = CacheEntry(
      at: _time(map['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      places: _maps(map['places']).map(NearbyPlace.fromJson).toList(),
    );
  });
  return cache;
}

Map<String, Object?> _extensions(Map<String, dynamic> json) {
  final preserved = <String, Object?>{};
  final nested = json['extensions'];
  if (nested is Map) {
    nested.forEach((key, value) => preserved['$key'] = value);
  }
  json.forEach((key, value) {
    if (!_knownKeys.contains(key)) preserved[key] = value;
  });
  return preserved;
}

Map<String, int> _intMap(Object? value) {
  final json = _map(value);
  if (json == null) return {};
  return json.map((key, item) => MapEntry(key, asInt(item, 0)));
}

Map<String, DateTime> _timeMap(Object? value) {
  final json = _map(value);
  if (json == null) return {};
  final out = <String, DateTime>{};
  json.forEach((key, item) {
    final time = _time(item);
    if (time != null) out[key] = time;
  });
  return out;
}

List<Map<String, dynamic>> _maps(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
}

List<String> _strings(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => '$item').toList();
}

Map<String, dynamic>? _map(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

DateTime? _time(Object? value) {
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.round());
  return null;
}

int? _millis(DateTime? time) => time?.millisecondsSinceEpoch;

PlaceKind? _kind(Object? value) => _byName(PlaceKind.values, value);
MarkStatus? _status(Object? value) => _byName(MarkStatus.values, value);
QuietKind? _quiet(Object? value) => _byName(QuietKind.values, value);
RingerMode? _ringer(Object? value) => _byName(RingerMode.values, value);
RadioDesire? _radio(Object? value) => _byName(RadioDesire.values, value);
NoticeKind? _noticeKind(Object? value) => _byName(NoticeKind.values, value);
NoticePurpose? _purpose(Object? value) => _byName(NoticePurpose.values, value);

T? _byName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
