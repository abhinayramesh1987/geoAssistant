class Thresholds {
  double homeRadiusMin;
  double homeRadiusMax;
  int homeNights;
  int baseDays;
  int temporaryNights;
  double moveMeters;
  double travelMeters;
  double temporaryExpireMeters;
  int temporaryExpireDays;
  double silenceBlockMps;
  double stillMps;
  double movingMps;
  int silenceLookupSec;
  int silenceDwellSec;
  int cinemaDwellSec;
  int streetMoveSec;
  double approachM;
  double joinHomeM;
  double nearHomeM;
  double silenceRadiusM;
  double silenceExitPadM;
  double placePickM;
  double accuracyMaxM;
  int maxConfirmsPerDay;
  int maxAsks;
  int cooldownDays;
  int promptExpireMin;
  int noticeGapHours;
  int undoWindowMin;
  double hotspotFixedStdM;
  double hotspotMobileStdM;
  int hotspotMinObs;
  int tuneWeeks;
  int tunerPeriodDays;
  double undoRateLimit;
  double acceptRateLimit;
  int minActionsToTune;
  int minPromptsToTune;
  int? quietStartHour;
  int? quietEndHour;

  Thresholds({
    this.homeRadiusMin = 40,
    this.homeRadiusMax = 180,
    this.homeNights = 4,
    this.baseDays = 3,
    this.temporaryNights = 2,
    this.moveMeters = 500,
    this.travelMeters = 20000,
    this.temporaryExpireMeters = 50000,
    this.temporaryExpireDays = 7,
    this.silenceBlockMps = 8 / 3.6,
    this.stillMps = 1,
    this.movingMps = 1.5,
    this.silenceLookupSec = 120,
    this.silenceDwellSec = 120,
    this.cinemaDwellSec = 600,
    this.streetMoveSec = 45,
    this.approachM = 300,
    this.joinHomeM = 400,
    this.nearHomeM = 250,
    this.silenceRadiusM = 50,
    this.silenceExitPadM = 30,
    this.placePickM = 60,
    this.accuracyMaxM = 40,
    this.maxConfirmsPerDay = 1,
    this.maxAsks = 2,
    this.cooldownDays = 14,
    this.promptExpireMin = 30,
    this.noticeGapHours = 3,
    this.undoWindowMin = 3,
    this.hotspotFixedStdM = 60,
    this.hotspotMobileStdM = 200,
    this.hotspotMinObs = 3,
    this.tuneWeeks = 3,
    this.tunerPeriodDays = 7,
    this.undoRateLimit = 0.15,
    this.acceptRateLimit = 0.3,
    this.minActionsToTune = 5,
    this.minPromptsToTune = 5,
    this.quietStartHour,
    this.quietEndHour,
  });

  Thresholds clone() {
    return Thresholds(
      homeRadiusMin: homeRadiusMin,
      homeRadiusMax: homeRadiusMax,
      homeNights: homeNights,
      baseDays: baseDays,
      temporaryNights: temporaryNights,
      moveMeters: moveMeters,
      travelMeters: travelMeters,
      temporaryExpireMeters: temporaryExpireMeters,
      temporaryExpireDays: temporaryExpireDays,
      silenceBlockMps: silenceBlockMps,
      stillMps: stillMps,
      movingMps: movingMps,
      silenceLookupSec: silenceLookupSec,
      silenceDwellSec: silenceDwellSec,
      cinemaDwellSec: cinemaDwellSec,
      streetMoveSec: streetMoveSec,
      approachM: approachM,
      joinHomeM: joinHomeM,
      nearHomeM: nearHomeM,
      silenceRadiusM: silenceRadiusM,
      silenceExitPadM: silenceExitPadM,
      placePickM: placePickM,
      accuracyMaxM: accuracyMaxM,
      maxConfirmsPerDay: maxConfirmsPerDay,
      maxAsks: maxAsks,
      cooldownDays: cooldownDays,
      promptExpireMin: promptExpireMin,
      noticeGapHours: noticeGapHours,
      undoWindowMin: undoWindowMin,
      hotspotFixedStdM: hotspotFixedStdM,
      hotspotMobileStdM: hotspotMobileStdM,
      hotspotMinObs: hotspotMinObs,
      tuneWeeks: tuneWeeks,
      tunerPeriodDays: tunerPeriodDays,
      undoRateLimit: undoRateLimit,
      acceptRateLimit: acceptRateLimit,
      minActionsToTune: minActionsToTune,
      minPromptsToTune: minPromptsToTune,
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );
  }

  Map<String, dynamic> toJson() => {
    'homeRadiusMin': homeRadiusMin,
    'homeRadiusMax': homeRadiusMax,
    'homeNights': homeNights,
    'baseDays': baseDays,
    'temporaryNights': temporaryNights,
    'moveMeters': moveMeters,
    'travelMeters': travelMeters,
    'temporaryExpireMeters': temporaryExpireMeters,
    'temporaryExpireDays': temporaryExpireDays,
    'silenceBlockMps': silenceBlockMps,
    'stillMps': stillMps,
    'movingMps': movingMps,
    'silenceLookupSec': silenceLookupSec,
    'silenceDwellSec': silenceDwellSec,
    'cinemaDwellSec': cinemaDwellSec,
    'streetMoveSec': streetMoveSec,
    'approachM': approachM,
    'joinHomeM': joinHomeM,
    'nearHomeM': nearHomeM,
    'silenceRadiusM': silenceRadiusM,
    'silenceExitPadM': silenceExitPadM,
    'placePickM': placePickM,
    'accuracyMaxM': accuracyMaxM,
    'maxConfirmsPerDay': maxConfirmsPerDay,
    'maxAsks': maxAsks,
    'cooldownDays': cooldownDays,
    'promptExpireMin': promptExpireMin,
    'noticeGapHours': noticeGapHours,
    'undoWindowMin': undoWindowMin,
    'hotspotFixedStdM': hotspotFixedStdM,
    'hotspotMobileStdM': hotspotMobileStdM,
    'hotspotMinObs': hotspotMinObs,
    'tuneWeeks': tuneWeeks,
    'tunerPeriodDays': tunerPeriodDays,
    'undoRateLimit': undoRateLimit,
    'acceptRateLimit': acceptRateLimit,
    'minActionsToTune': minActionsToTune,
    'minPromptsToTune': minPromptsToTune,
    'quietStartHour': quietStartHour,
    'quietEndHour': quietEndHour,
  };

  static Thresholds fromJson(Map<String, dynamic>? json) {
    final t = Thresholds();
    if (json == null) return t;
    double d(String key, double fallback) => _asDouble(json[key], fallback);
    int i(String key, int fallback) => _asInt(json[key], fallback);
    t.homeRadiusMin = d('homeRadiusMin', t.homeRadiusMin);
    t.homeRadiusMax = d('homeRadiusMax', t.homeRadiusMax);
    t.homeNights = i('homeNights', t.homeNights);
    t.baseDays = i('baseDays', t.baseDays);
    t.temporaryNights = i('temporaryNights', t.temporaryNights);
    t.moveMeters = d('moveMeters', t.moveMeters);
    t.travelMeters = d('travelMeters', t.travelMeters);
    t.temporaryExpireMeters = d(
      'temporaryExpireMeters',
      t.temporaryExpireMeters,
    );
    t.temporaryExpireDays = i('temporaryExpireDays', t.temporaryExpireDays);
    t.silenceBlockMps = d('silenceBlockMps', t.silenceBlockMps);
    t.stillMps = d('stillMps', t.stillMps);
    t.movingMps = d('movingMps', t.movingMps);
    t.silenceLookupSec = i('silenceLookupSec', t.silenceLookupSec);
    t.silenceDwellSec = i('silenceDwellSec', t.silenceDwellSec);
    t.cinemaDwellSec = i('cinemaDwellSec', t.cinemaDwellSec);
    t.streetMoveSec = i('streetMoveSec', t.streetMoveSec);
    t.approachM = d('approachM', t.approachM);
    t.joinHomeM = d('joinHomeM', t.joinHomeM);
    t.nearHomeM = d('nearHomeM', t.nearHomeM);
    t.silenceRadiusM = d('silenceRadiusM', t.silenceRadiusM);
    t.silenceExitPadM = d('silenceExitPadM', t.silenceExitPadM);
    t.placePickM = d('placePickM', t.placePickM);
    t.accuracyMaxM = d('accuracyMaxM', t.accuracyMaxM);
    t.maxConfirmsPerDay = i('maxConfirmsPerDay', t.maxConfirmsPerDay);
    t.maxAsks = i('maxAsks', t.maxAsks);
    t.cooldownDays = i('cooldownDays', t.cooldownDays);
    t.promptExpireMin = i('promptExpireMin', t.promptExpireMin);
    t.noticeGapHours = i('noticeGapHours', t.noticeGapHours);
    t.undoWindowMin = i('undoWindowMin', t.undoWindowMin);
    t.hotspotFixedStdM = d('hotspotFixedStdM', t.hotspotFixedStdM);
    t.hotspotMobileStdM = d('hotspotMobileStdM', t.hotspotMobileStdM);
    t.hotspotMinObs = i('hotspotMinObs', t.hotspotMinObs);
    t.tuneWeeks = i('tuneWeeks', t.tuneWeeks);
    t.tunerPeriodDays = i('tunerPeriodDays', t.tunerPeriodDays);
    t.undoRateLimit = d('undoRateLimit', t.undoRateLimit);
    t.acceptRateLimit = d('acceptRateLimit', t.acceptRateLimit);
    t.minActionsToTune = i('minActionsToTune', t.minActionsToTune);
    t.minPromptsToTune = i('minPromptsToTune', t.minPromptsToTune);
    if (json['quietStartHour'] != null) {
      t.quietStartHour = _asInt(json['quietStartHour'], 0);
    }
    if (json['quietEndHour'] != null) {
      t.quietEndHour = _asInt(json['quietEndHour'], 0);
    }
    return t;
  }
}

int _asInt(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.round();
  return fallback;
}

double _asDouble(Object? value, double fallback) {
  if (value is num) return value.toDouble();
  return fallback;
}
