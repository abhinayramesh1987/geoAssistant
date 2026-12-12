import 'geo.dart';
import 'thresholds.dart';

enum PlaceKind { home, base, silence, temporary, other }

enum MarkStatus { shadow, cooling, dormant, marked, rejected, suspended }

enum QuietKind { worship, court, library, civic, funeral, embassy, hospital, cinema }

enum RingerMode { unchanged, normal, vibrate, silent }

enum RadioDesire { leave, on, off }

enum Decision { yes, no, later }

enum NoticeKind { confirm, needsYou, done }

enum NoticeStep { none, wifi, silentPermission }

enum NoticePurpose {
  markHome,
  markBase,
  markSilence,
  markTemporary,
  moveHome,
  wifiOn,
  wifiOff,
  silentAccess,
  stopped,
  silenced,
  restored,
}

enum Mood { home, quiet, out, learning, paused, ready, usual }

class NearbyPlace {
  final String id;
  final String name;
  final double lat;
  final double lon;
  final QuietKind? kind;

  const NearbyPlace({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    this.kind,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': lat,
    'lon': lon,
    'kind': kind?.name,
  };

  static NearbyPlace fromJson(Map<String, dynamic> json) {
    return NearbyPlace(
      id: '${json['id']}',
      name: '${json['name'] ?? 'Place'}',
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
      kind: _quietKind(json['kind'] as String?),
    );
  }
}

class Place {
  String id;
  PlaceKind kind;
  MarkStatus status;
  double lat;
  double lon;
  double radiusM;
  List<String> supportDays;
  List<LatLng> samples;
  int askCount;
  DateTime? lastAskedAt;
  DateTime? cooldownUntil;
  String? mapPlaceId;
  String label;
  QuietKind? quietKind;
  RingerMode silenceStyle;
  List<String> bssids;
  int undoCount;
  int successCount;
  int restoreNotices;
  List<String> manualDays;
  int dwellRequiredSec;
  bool chargingSeen;
  bool suspendNotified;
  String? skipAskDay;
  DateTime? lastSeenAt;

  Place({
    required this.id,
    required this.kind,
    this.status = MarkStatus.shadow,
    required this.lat,
    required this.lon,
    this.radiusM = 40,
    List<String>? supportDays,
    List<LatLng>? samples,
    this.askCount = 0,
    this.lastAskedAt,
    this.cooldownUntil,
    this.mapPlaceId,
    this.label = '',
    this.quietKind,
    this.silenceStyle = RingerMode.silent,
    List<String>? bssids,
    this.undoCount = 0,
    this.successCount = 0,
    this.restoreNotices = 0,
    List<String>? manualDays,
    this.dwellRequiredSec = 120,
    this.chargingSeen = false,
    this.suspendNotified = false,
    this.skipAskDay,
    this.lastSeenAt,
  }) : supportDays = [...?supportDays],
       samples = [...?samples],
       bssids = [...?bssids],
       manualDays = [...?manualDays];

  int get manualSilenceCount => manualDays.length;

  Place clone() {
    return Place(
      id: id,
      kind: kind,
      status: status,
      lat: lat,
      lon: lon,
      radiusM: radiusM,
      supportDays: supportDays,
      samples: samples,
      askCount: askCount,
      lastAskedAt: lastAskedAt,
      cooldownUntil: cooldownUntil,
      mapPlaceId: mapPlaceId,
      label: label,
      quietKind: quietKind,
      silenceStyle: silenceStyle,
      bssids: bssids,
      undoCount: undoCount,
      successCount: successCount,
      restoreNotices: restoreNotices,
      manualDays: manualDays,
      dwellRequiredSec: dwellRequiredSec,
      chargingSeen: chargingSeen,
      suspendNotified: suspendNotified,
      skipAskDay: skipAskDay,
      lastSeenAt: lastSeenAt,
    );
  }
}

class RadioStat {
  String bssid;
  String? ssid;
  List<LatLng> points;
  String klass;

  RadioStat({
    required this.bssid,
    this.ssid,
    List<LatLng>? points,
    this.klass = 'unknown',
  }) : points = [...?points];

  RadioStat clone() => RadioStat(bssid: bssid, ssid: ssid, points: points, klass: klass);
}

class Visit {
  String id;
  DateTime started;
  DateTime lastSample;
  double lat;
  double lon;
  double accuracyM;
  bool charging;
  String? bssid;
  bool lookupRequested;
  bool visitCounted;
  bool manualCounted;
  bool waitingLonger;
  bool creditedHome;
  bool creditedBase;
  double maxSpeedMps;
  String? candidatePlaceId;
  String? pendingMapId;
  String? pendingName;
  QuietKind? pendingKind;
  double pendingLat;
  double pendingLon;

  Visit({
    required this.id,
    required this.started,
    required this.lastSample,
    required this.lat,
    required this.lon,
    required this.accuracyM,
    this.charging = false,
    this.bssid,
    this.lookupRequested = false,
    this.visitCounted = false,
    this.manualCounted = false,
    this.waitingLonger = false,
    this.creditedHome = false,
    this.creditedBase = false,
    this.maxSpeedMps = 0,
    this.candidatePlaceId,
    this.pendingMapId,
    this.pendingName,
    this.pendingKind,
    this.pendingLat = 0,
    this.pendingLon = 0,
  });

  Visit clone() {
    return Visit(
      id: id,
      started: started,
      lastSample: lastSample,
      lat: lat,
      lon: lon,
      accuracyM: accuracyM,
      charging: charging,
      bssid: bssid,
      lookupRequested: lookupRequested,
      visitCounted: visitCounted,
      manualCounted: manualCounted,
      waitingLonger: waitingLonger,
      creditedHome: creditedHome,
      creditedBase: creditedBase,
      maxSpeedMps: maxSpeedMps,
      candidatePlaceId: candidatePlaceId,
      pendingMapId: pendingMapId,
      pendingName: pendingName,
      pendingKind: pendingKind,
      pendingLat: pendingLat,
      pendingLon: pendingLon,
    );
  }
}

class PendingNotice {
  String id;
  NoticeKind kind;
  NoticePurpose purpose;
  String title;
  String body;
  String? placeId;
  String dedupeKey;
  DateTime createdAt;
  DateTime expiresAt;
  bool headsUp;
  NoticeStep step;

  PendingNotice({
    required this.id,
    required this.kind,
    required this.purpose,
    required this.title,
    required this.body,
    this.placeId,
    required this.dedupeKey,
    required this.createdAt,
    required this.expiresAt,
    this.headsUp = false,
    this.step = NoticeStep.none,
  });

  PendingNotice clone() {
    return PendingNotice(
      id: id,
      kind: kind,
      purpose: purpose,
      title: title,
      body: body,
      placeId: placeId,
      dedupeKey: dedupeKey,
      createdAt: createdAt,
      expiresAt: expiresAt,
      headsUp: headsUp,
      step: step,
    );
  }

  String get actionLabel {
    return switch (purpose) {
      NoticePurpose.wifiOn => 'Turn on Wi-Fi',
      NoticePurpose.wifiOff => 'Turn off Wi-Fi',
      NoticePurpose.silentAccess => step == NoticeStep.silentPermission ? 'Allow' : 'OK',
      _ => 'OK',
    };
  }
}

class ActionRecord {
  String id;
  DateTime at;
  String placeId;
  String action;
  bool undone;
  RingerMode previousRinger;

  ActionRecord({
    required this.id,
    required this.at,
    required this.placeId,
    required this.action,
    this.undone = false,
    this.previousRinger = RingerMode.normal,
  });

  ActionRecord clone() {
    return ActionRecord(
      id: id,
      at: at,
      placeId: placeId,
      action: action,
      undone: undone,
      previousRinger: previousRinger,
    );
  }
}

class CacheEntry {
  DateTime at;
  List<NearbyPlace> places;

  CacheEntry({required this.at, required List<NearbyPlace> places}) : places = [...places];

  CacheEntry clone() => CacheEntry(at: at, places: places);
}

class Posture {
  RingerMode ringer;
  RadioDesire wifi;
  RadioDesire bluetooth;
  bool frozen;

  Posture({
    this.ringer = RingerMode.unchanged,
    this.wifi = RadioDesire.leave,
    this.bluetooth = RadioDesire.leave,
    this.frozen = false,
  });

  Posture clone() => Posture(ringer: ringer, wifi: wifi, bluetooth: bluetooth, frozen: frozen);
}

class DeviceCapabilities {
  bool canToggleWifi;
  bool canToggleBluetooth;
  bool canSetSilent;
  bool offersPanels;
  bool canRequestSilent;

  DeviceCapabilities({
    this.canToggleWifi = false,
    this.canToggleBluetooth = false,
    this.canSetSilent = false,
    this.offersPanels = false,
    this.canRequestSilent = false,
  });

  DeviceCapabilities clone() {
    return DeviceCapabilities(
      canToggleWifi: canToggleWifi,
      canToggleBluetooth: canToggleBluetooth,
      canSetSilent: canSetSilent,
      offersPanels: offersPanels,
      canRequestSilent: canRequestSilent,
    );
  }
}

class WatchRegion {
  final String id;
  final double lat;
  final double lon;
  final double radiusM;

  const WatchRegion({
    required this.id,
    required this.lat,
    required this.lon,
    required this.radiusM,
  });
}

class EngineState {
  int schemaVersion;
  bool safeMode;
  bool persistLocked;
  Thresholds thresholds;
  List<Place> places;
  List<RadioStat> radios;
  Visit? visit;
  DateTime? movingSince;
  DateTime? stillSince;
  double lat;
  double lon;
  Posture posture;
  Posture applied;
  PendingNotice? pending;
  String budgetDay;
  int confirmsToday;
  DateTime? lastNoticeAt;
  List<ActionRecord> actions;
  Map<String, CacheEntry> lookupCache;
  DateTime? tunerRanAt;
  Map<String, int> tuneStreaks;
  List<String> log;
  DeviceCapabilities capabilities;
  Map<String, DateTime> blockedUntil;
  bool wifiAssociated;
  String? connectedBssid;
  bool bluetoothInUse;
  String regionSignature;
  List<String> promptResults;
  List<String> quietHourMarks;
  Map<String, Object?> extensions;
  RingerMode ringerBeforeSilence;
  bool silenceApplied;
  String? activeSilencePlaceId;

  EngineState({
    this.schemaVersion = currentSchemaVersion,
    this.safeMode = false,
    this.persistLocked = false,
    Thresholds? thresholds,
    List<Place>? places,
    List<RadioStat>? radios,
    this.visit,
    this.movingSince,
    this.stillSince,
    this.lat = 0,
    this.lon = 0,
    Posture? posture,
    Posture? applied,
    this.pending,
    this.budgetDay = '',
    this.confirmsToday = 0,
    this.lastNoticeAt,
    List<ActionRecord>? actions,
    Map<String, CacheEntry>? lookupCache,
    this.tunerRanAt,
    Map<String, int>? tuneStreaks,
    List<String>? log,
    DeviceCapabilities? capabilities,
    Map<String, DateTime>? blockedUntil,
    this.wifiAssociated = false,
    this.connectedBssid,
    this.bluetoothInUse = false,
    this.regionSignature = '',
    List<String>? promptResults,
    List<String>? quietHourMarks,
    Map<String, Object?>? extensions,
    this.ringerBeforeSilence = RingerMode.normal,
    this.silenceApplied = false,
    this.activeSilencePlaceId,
  }) : thresholds = thresholds ?? Thresholds(),
       places = [...?places],
       radios = [...?radios],
       posture = posture ?? Posture(),
       applied = applied ?? Posture(),
       actions = [...?actions],
       lookupCache = {...?lookupCache},
       tuneStreaks = {...?tuneStreaks},
       log = [...?log],
       capabilities = capabilities ?? DeviceCapabilities(),
       blockedUntil = {...?blockedUntil},
       promptResults = [...?promptResults],
       quietHourMarks = [...?quietHourMarks],
       extensions = {...?extensions};

  factory EngineState.initial() => EngineState();

  EngineState clone() {
    return EngineState(
      schemaVersion: schemaVersion,
      safeMode: safeMode,
      persistLocked: persistLocked,
      thresholds: thresholds.clone(),
      places: places.map((place) => place.clone()).toList(),
      radios: radios.map((radio) => radio.clone()).toList(),
      visit: visit?.clone(),
      movingSince: movingSince,
      stillSince: stillSince,
      lat: lat,
      lon: lon,
      posture: posture.clone(),
      applied: applied.clone(),
      pending: pending?.clone(),
      budgetDay: budgetDay,
      confirmsToday: confirmsToday,
      lastNoticeAt: lastNoticeAt,
      actions: actions.map((action) => action.clone()).toList(),
      lookupCache: lookupCache.map((key, value) => MapEntry(key, value.clone())),
      tunerRanAt: tunerRanAt,
      tuneStreaks: tuneStreaks,
      log: log,
      capabilities: capabilities.clone(),
      blockedUntil: blockedUntil,
      wifiAssociated: wifiAssociated,
      connectedBssid: connectedBssid,
      bluetoothInUse: bluetoothInUse,
      regionSignature: regionSignature,
      promptResults: promptResults,
      quietHourMarks: quietHourMarks,
      extensions: extensions,
      ringerBeforeSilence: ringerBeforeSilence,
      silenceApplied: silenceApplied,
      activeSilencePlaceId: activeSilencePlaceId,
    );
  }

  void addLog(String line) {
    log.add(line);
    if (log.length > 80) {
      log.removeRange(0, log.length - 80);
    }
  }

  Place? placeById(String? id) {
    if (id == null) return null;
    for (final place in places) {
      if (place.id == id) return place;
    }
    return null;
  }
}

const int currentSchemaVersion = 3;

QuietKind? _quietKind(String? name) {
  if (name == null) return null;
  for (final kind in QuietKind.values) {
    if (kind.name == name) return kind;
  }
  return null;
}
