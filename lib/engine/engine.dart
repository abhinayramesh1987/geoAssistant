import 'dart:math' as math;

import 'geo.dart';
import 'models.dart';

sealed class EngineEvent {
  const EngineEvent(this.at);
  final DateTime at;
}

class MotionSample extends EngineEvent {
  const MotionSample({
    required DateTime at,
    required this.lat,
    required this.lon,
    required this.accuracyM,
    required this.speedMps,
    this.charging = false,
  }) : super(at);

  final double lat;
  final double lon;
  final double accuracyM;
  final double speedMps;
  final bool charging;
}

class WifiSample extends EngineEvent {
  const WifiSample({
    required DateTime at,
    required this.associated,
    this.bssid,
    this.ssid,
    this.metered = false,
    this.hasInternet = false,
    this.lat,
    this.lon,
  }) : super(at);

  final bool associated;
  final String? bssid;
  final String? ssid;
  final bool metered;
  final bool hasInternet;
  final double? lat;
  final double? lon;
}

class BluetoothSample extends EngineEvent {
  const BluetoothSample({required DateTime at, required this.audioOrCarConnected}) : super(at);
  final bool audioOrCarConnected;
}

class PlacesFound extends EngineEvent {
  const PlacesFound({
    required DateTime at,
    required this.lat,
    required this.lon,
    required this.places,
  }) : super(at);

  final double lat;
  final double lon;
  final List<NearbyPlace> places;
}

class UserDecision extends EngineEvent {
  const UserDecision({
    required DateTime at,
    required this.noticeId,
    required this.decision,
    this.panelOpened = false,
  }) : super(at);
  final String noticeId;
  final Decision decision;
  final bool panelOpened;
}

class UserUndo extends EngineEvent {
  const UserUndo(super.at);
}

class ManualRinger extends EngineEvent {
  const ManualRinger({required DateTime at, required this.mode}) : super(at);
  final RingerMode mode;
}

class CapabilityReport extends EngineEvent {
  const CapabilityReport({required DateTime at, required this.capabilities}) : super(at);
  final DeviceCapabilities capabilities;
}

class AppResume extends EngineEvent {
  const AppResume(super.at);
}

sealed class Effect {}

class ShowNotice extends Effect {
  ShowNotice(this.notice);
  final PendingNotice notice;
}

class ApplyPosture extends Effect {
  ApplyPosture(this.posture, {required this.applyWifi, required this.applyRinger, required this.reason});
  final Posture posture;
  final bool applyWifi;
  final bool applyRinger;
  final String reason;
}

class RequestPlaceLookup extends Effect {
  RequestPlaceLookup(this.lat, this.lon);
  final double lat;
  final double lon;
}

class WatchRegions extends Effect {
  WatchRegions(this.regions);
  final List<WatchRegion> regions;
}

class OpenWifiPanel extends Effect {}

class OpenNotificationPolicy extends Effect {}

class StepResult {
  const StepResult(this.state, this.effects);
  final EngineState state;
  final List<Effect> effects;
}

class Engine {
  StepResult step(EngineState input, EngineEvent event) {
    final state = input.clone();
    final effects = <Effect>[];
    if (state.safeMode) {
      return StepResult(state, effects);
    }
    _rollDay(state, event.at);
    _runTuner(state, event.at);
    if (event is UserDecision) {
      _onDecision(state, event, effects);
    } else {
      _expirePending(state, event.at);
      switch (event) {
        case MotionSample():
          _onMotion(state, event, effects);
        case WifiSample():
          _onWifi(state, event, effects);
        case BluetoothSample():
          state.bluetoothInUse = event.audioOrCarConnected;
          _reconcileRadios(state, event.at, effects);
        case PlacesFound():
          _onPlaces(state, event, effects);
        case UserUndo():
          _onUndo(state, event, effects);
        case ManualRinger():
          _onManual(state, event, effects);
        case CapabilityReport():
          _onCapability(state, event, effects);
        case AppResume():
          _reconcileRadios(state, event.at, effects);
          _maybePrompt(state, event.at, effects);
        case UserDecision():
          break;
      }
    }
    _syncRegions(state, effects);
    return StepResult(state, effects);
  }

  void _rollDay(EngineState state, DateTime at) {
    final day = dayKey(at);
    if (state.budgetDay != day) {
      state.budgetDay = day;
      state.confirmsToday = 0;
    }
  }

  void _runTuner(EngineState state, DateTime at) {
    if (state.tunerRanAt == null) {
      state.tunerRanAt = at;
      return;
    }
    if (at.difference(state.tunerRanAt!) < Duration(days: state.thresholds.tunerPeriodDays)) {
      return;
    }
    final silence = state.actions.where((action) => action.action == 'silence').toList();
    final recent = silence.length > 20 ? silence.sublist(silence.length - 20) : silence;
    if (recent.length >= state.thresholds.minActionsToTune) {
      final undoRate = recent.where((action) => action.undone).length / recent.length;
      if (undoRate > state.thresholds.undoRateLimit) {
        state.tuneStreaks['undo'] = (state.tuneStreaks['undo'] ?? 0) + 1;
      } else {
        state.tuneStreaks['undo'] = 0;
      }
    }
    if (state.promptResults.length >= state.thresholds.minPromptsToTune) {
      final yes = state.promptResults.where((result) => result == 'yes').length;
      if (yes / state.promptResults.length < state.thresholds.acceptRateLimit) {
        state.tuneStreaks['ask'] = (state.tuneStreaks['ask'] ?? 0) + 1;
      } else {
        state.tuneStreaks['ask'] = 0;
      }
    }
    if ((state.tuneStreaks['undo'] ?? 0) >= state.thresholds.tuneWeeks) {
      final next = (state.thresholds.silenceDwellSec * 1.2).round();
      state.thresholds.silenceDwellSec = math.min(600, math.max(state.thresholds.silenceLookupSec, next));
      state.tuneStreaks['undo'] = 0;
      state.addLog('I will wait a little longer before asking to be quiet.');
    }
    if ((state.tuneStreaks['ask'] ?? 0) >= state.thresholds.tuneWeeks) {
      state.thresholds.homeNights = math.min(7, state.thresholds.homeNights + 1);
      state.tuneStreaks['ask'] = 0;
      state.addLog('I will wait for one more night before I ask about home.');
    }
    state.tunerRanAt = at;
  }

  void _onMotion(EngineState state, MotionSample event, List<Effect> effects) {
    state.lat = event.lat;
    state.lon = event.lon;
    _trackMotion(state, event);
    final visit = state.visit;
    if (visit != null) {
      final gap = event.at.difference(visit.lastSample);
      final distance = distanceMeters(visit.lat, visit.lon, event.lat, event.lon);
      final jump = gap > const Duration(minutes: 20);
      final moved = distance > math.max(80, event.accuracyM) && event.speedMps >= state.thresholds.stillMps;
      final tooFast = event.speedMps >= state.thresholds.silenceBlockMps;
      final continueAsleep = jump &&
          distance <= 80 &&
          event.at.difference(visit.started) < const Duration(hours: 16);
      if (continueAsleep && !tooFast) {
        _touchVisit(visit, event);
        _creditOpenVisit(state, visit, event.at);
      } else if (jump || moved || tooFast) {
        _closeVisit(state, event.at, event.speedMps, effects);
        if (event.speedMps < state.thresholds.stillMps && !tooFast) {
          state.visit = _openVisit(event);
        }
      } else {
        _touchVisit(visit, event);
        _creditOpenVisit(state, visit, event.at);
      }
    } else if (event.speedMps < state.thresholds.stillMps &&
        event.speedMps < state.thresholds.silenceBlockMps) {
      state.visit = _openVisit(event);
    }
    _maybeSilence(state, event, effects);
    _maybePrompt(state, event.at, effects);
    _dismissIfLeft(state, event.speedMps, event.at);
    _expireTemporary(state, event.at);
    _reconcileRadios(state, event.at, effects);
  }

  void _trackMotion(EngineState state, MotionSample event) {
    if (event.speedMps >= state.thresholds.movingMps) {
      state.movingSince ??= event.at;
      state.stillSince = null;
    } else if (event.speedMps < state.thresholds.stillMps) {
      state.stillSince ??= event.at;
      state.movingSince = null;
    }
  }

  Visit _openVisit(MotionSample event) {
    return Visit(
      id: 'visit-${event.at.millisecondsSinceEpoch}',
      started: event.at,
      lastSample: event.at,
      lat: event.lat,
      lon: event.lon,
      accuracyM: event.accuracyM,
      charging: event.charging,
      maxSpeedMps: event.speedMps,
    );
  }

  void _touchVisit(Visit visit, MotionSample event) {
    visit.lastSample = event.at;
    if (event.charging) visit.charging = true;
    if (event.speedMps > visit.maxSpeedMps) visit.maxSpeedMps = event.speedMps;
    if (event.accuracyM < visit.accuracyM) visit.accuracyM = event.accuracyM;
  }

  void _closeVisit(EngineState state, DateTime at, double speed, List<Effect> effects) {
    final visit = state.visit;
    if (visit == null) return;
    _creditOpenVisit(state, visit, at);
    _dismissIfLeft(state, speed, at);
    if (state.silenceApplied) _restoreSilence(state, at, effects);
    state.visit = null;
  }

  void _creditOpenVisit(EngineState state, Visit visit, DateTime at) {
    _creditHome(state, visit, at);
    _creditBase(state, visit, at);
    _touchSeen(state, at);
  }

  void _creditHome(EngineState state, Visit visit, DateTime at) {
    if (visit.creditedHome) return;
    if (nightOverlap(visit.started, at) < const Duration(hours: 3)) return;
    if (at.difference(visit.started) < const Duration(hours: 3)) return;
    visit.creditedHome = true;
    final marked = _markedOf(state, PlaceKind.home);
    if (marked != null && distanceMeters(marked.lat, marked.lon, visit.lat, visit.lon) >= state.thresholds.travelMeters) {
      _creditTemporary(state, visit, at);
      state.addLog('Night away from home counted.');
      return;
    }
    final place = _join(state, PlaceKind.home, visit.lat, visit.lon, state.thresholds.joinHomeM, 'Home');
    _addSample(place, visit.lat, visit.lon, at);
    _addDay(place, at);
    if (visit.charging) place.chargingSeen = true;
    if (visit.bssid != null && !place.bssids.contains(visit.bssid)) {
      place.bssids.add(visit.bssid!);
    }
    _recompute(place, state);
    state.addLog('Night counted · ${place.supportDays.length}');
    for (final temporary in state.places.where(
      (item) => item.kind == PlaceKind.temporary && item.status == MarkStatus.marked,
    )) {
      temporary.status = MarkStatus.rejected;
      state.addLog('Temporary base ended.');
    }
  }

  void _creditTemporary(EngineState state, Visit visit, DateTime at) {
    final place = _join(
      state,
      PlaceKind.temporary,
      visit.lat,
      visit.lon,
      state.thresholds.joinHomeM,
      'Temporary base',
    );
    _addSample(place, visit.lat, visit.lon, at);
    _addDay(place, at);
    _recompute(place, state);
  }

  void _creditBase(EngineState state, Visit visit, DateTime at) {
    if (visit.creditedBase || visit.creditedHome) return;
    if (at.difference(visit.started) < const Duration(hours: 2)) return;
    if (!isWeekday(visit.started) || !isWeekday(at)) return;
    if (dayKey(visit.started) != dayKey(at)) return;
    if (visit.started.hour < 8 || visit.started.hour >= 18) return;
    if (_nearHome(state, visit.lat, visit.lon)) return;
    visit.creditedBase = true;
    final place = _join(state, PlaceKind.base, visit.lat, visit.lon, state.thresholds.joinHomeM, 'Regular place');
    _addSample(place, visit.lat, visit.lon, at);
    _addDay(place, at);
    if (visit.bssid != null && !place.bssids.contains(visit.bssid)) {
      place.bssids.add(visit.bssid!);
    }
    _recompute(place, state);
    state.addLog('Weekday counted · ${place.supportDays.length}');
  }

  void _maybeSilence(EngineState state, MotionSample event, List<Effect> effects) {
    final visit = state.visit;
    if (visit == null) return;
    if (visit.maxSpeedMps >= state.thresholds.silenceBlockMps) return;
    if (visit.accuracyM > state.thresholds.accuracyMaxM) return;
    final dwell = event.at.difference(visit.started);
    if (dwell < Duration(seconds: state.thresholds.silenceLookupSec)) return;
    if (visit.waitingLonger && dwell >= Duration(seconds: _pendingDwell(state, visit))) {
      _commitPendingQuiet(state, visit, event.at, effects);
      return;
    }
    if (visit.lookupRequested) return;
    final key = _cacheKey(visit.lat, visit.lon);
    final cached = state.lookupCache[key];
    visit.lookupRequested = true;
    if (cached != null && event.at.difference(cached.at) <= const Duration(days: 30)) {
      _absorbPlaces(state, visit, event.at, cached.places, effects);
      return;
    }
    effects.add(RequestPlaceLookup(visit.lat, visit.lon));
  }

  void _onPlaces(EngineState state, PlacesFound event, List<Effect> effects) {
    final visit = state.visit;
    final lat = visit?.lat ?? event.lat;
    final lon = visit?.lon ?? event.lon;
    final key = _cacheKey(lat, lon);
    state.lookupCache[key] = CacheEntry(at: event.at, places: event.places);
    _trimCache(state, event.at);
    if (visit == null) return;
    _absorbPlaces(state, visit, event.at, event.places, effects);
  }

  void _absorbPlaces(
    EngineState state,
    Visit visit,
    DateTime at,
    List<NearbyPlace> places,
    List<Effect> effects,
  ) {
    if (visit.maxSpeedMps >= state.thresholds.silenceBlockMps) return;
    final pick = _pickQuiet(places, visit.lat, visit.lon, state.thresholds.placePickM);
    if (pick == null || pick.kind == null) return;
    visit.pendingMapId = pick.id;
    visit.pendingName = pick.name;
    visit.pendingKind = pick.kind;
    visit.pendingLat = pick.lat;
    visit.pendingLon = pick.lon;
    final required = _dwellFor(state, pick.kind!);
    if (at.difference(visit.started) < Duration(seconds: required)) {
      visit.waitingLonger = true;
      return;
    }
    _commitPendingQuiet(state, visit, at, effects);
  }

  void _commitPendingQuiet(EngineState state, Visit visit, DateTime at, List<Effect> effects) {
    final mapId = visit.pendingMapId;
    final kind = visit.pendingKind;
    if (mapId == null || kind == null) return;
    visit.waitingLonger = false;
    final place = _silencePlace(
      state,
      mapId: mapId,
      name: visit.pendingName ?? 'Quiet place',
      kind: kind,
      lat: visit.pendingLat,
      lon: visit.pendingLon,
    );
    visit.candidatePlaceId = place.id;
    if (!visit.visitCounted) {
      _addDay(place, at);
      visit.visitCounted = true;
      state.addLog('Noticed ${place.label}.');
    }
    if (place.status == MarkStatus.marked) {
      _applySilence(state, place, at, effects);
      return;
    }
    if (place.status == MarkStatus.rejected ||
        place.status == MarkStatus.suspended ||
        place.status == MarkStatus.dormant) {
      return;
    }
    _maybePrompt(state, at, effects);
  }

  void _maybePrompt(EngineState state, DateTime at, List<Effect> effects) {
    if (state.stillSince == null || state.pending != null) return;
    final markedHome = _markedOf(state, PlaceKind.home);
    for (final place in state.places.where((item) => item.kind == PlaceKind.home)) {
      if (place.supportDays.length < state.thresholds.homeNights) continue;
      if (!homeAskWindow(at)) continue;
      if (!_inside(place, state.lat, state.lon, math.max(place.radiusM, 40)) && !_radioInside(state, place)) {
        continue;
      }
      if (markedHome != null &&
          place.id != markedHome.id &&
          distanceMeters(place.lat, place.lon, markedHome.lat, markedHome.lon) >= state.thresholds.moveMeters) {
        _showConfirm(
          state,
          place,
          at,
          effects,
          purpose: NoticePurpose.moveHome,
          title: 'Has home moved?',
          body: 'Your nights are somewhere new. I will not replace home until you say so.',
        );
        return;
      }
      if (place.status == MarkStatus.marked) continue;
      _showConfirm(
        state,
        place,
        at,
        effects,
        purpose: NoticePurpose.markHome,
        title: 'Mark this as home?',
        body: 'You stay here most nights. Wi-Fi can wake up when you arrive.',
      );
      return;
    }
    for (final place in state.places.where((item) => item.kind == PlaceKind.temporary)) {
      if (place.supportDays.length < state.thresholds.temporaryNights) continue;
      if (!homeAskWindow(at)) continue;
      if (!_inside(place, state.lat, state.lon, math.max(place.radiusM, 40))) continue;
      _showConfirm(
        state,
        place,
        at,
        effects,
        purpose: NoticePurpose.markTemporary,
        title: 'Mark this temporary base?',
        body: 'You have stayed here a couple of nights. Home stays where it was.',
      );
      return;
    }
    for (final place in state.places.where((item) => item.kind == PlaceKind.base)) {
      if (place.supportDays.length < state.thresholds.baseDays) continue;
      if (!baseAskWindow(at)) continue;
      if (!_inside(place, state.lat, state.lon, math.max(place.radiusM, 40))) continue;
      _showConfirm(
        state,
        place,
        at,
        effects,
        purpose: NoticePurpose.markBase,
        title: 'Mark this regular place?',
        body: 'You spend weekdays here. Wi-Fi can wake up when you arrive.',
      );
      return;
    }
    final visit = state.visit;
    if (visit?.candidatePlaceId != null && (visit!.visitCounted || _manualReady(state, visit.candidatePlaceId))) {
      final place = state.placeById(visit.candidatePlaceId);
      if (place != null &&
          (place.supportDays.length >= 2 || place.manualSilenceCount >= 2) &&
          at.difference(visit.started) >= Duration(seconds: place.dwellRequiredSec)) {
        final usual = place.manualSilenceCount >= 2;
        _showConfirm(
          state,
          place,
          at,
          effects,
          purpose: NoticePurpose.markSilence,
          title: 'Keep the phone quiet here?',
          body: usual
              ? 'You usually quiet the phone at ${place.label}. I can do it next time.'
              : 'This is ${place.label}. Next time I can switch on my own.',
        );
      }
    }
  }

  bool _manualReady(EngineState state, String? placeId) {
    final place = state.placeById(placeId);
    return place != null && place.manualSilenceCount >= 2;
  }

  void _showConfirm(
    EngineState state,
    Place place,
    DateTime at,
    List<Effect> effects, {
    required NoticePurpose purpose,
    required String title,
    required String body,
  }) {
    if (!_canAsk(state, place, at)) return;
    place.askCount += 1;
    place.lastAskedAt = at;
    state.confirmsToday += 1;
    state.lastNoticeAt = at;
    final notice = PendingNotice(
      id: 'confirm:${place.id}:${place.askCount}',
      kind: NoticeKind.confirm,
      purpose: purpose,
      title: title,
      body: body,
      placeId: place.id,
      dedupeKey: 'confirm:${place.id}',
      createdAt: at,
      expiresAt: at.add(Duration(minutes: state.thresholds.promptExpireMin)),
      headsUp: true,
    );
    state.pending = notice;
    effects.add(ShowNotice(notice));
  }

  bool _canAsk(EngineState state, Place place, DateTime at) {
    if (state.pending != null) return false;
    if (place.status == MarkStatus.rejected ||
        place.status == MarkStatus.dormant ||
        place.status == MarkStatus.marked ||
        place.status == MarkStatus.suspended) {
      return false;
    }
    if (place.askCount >= state.thresholds.maxAsks) return false;
    if (place.cooldownUntil != null && at.isBefore(place.cooldownUntil!)) return false;
    if (place.skipAskDay == dayKey(at)) return false;
    if (state.confirmsToday >= state.thresholds.maxConfirmsPerDay) return false;
    if (_withinGap(state, at)) return false;
    if (inQuietHours(state.thresholds, at)) return false;
    if (state.stillSince == null || state.movingSince != null) return false;
    return true;
  }

  void _onDecision(EngineState state, UserDecision event, List<Effect> effects) {
    final pending = state.pending;
    if (pending == null || pending.id != event.noticeId) return;
    final place = state.placeById(pending.placeId);
    state.pending = null;
    switch (event.decision) {
      case Decision.yes:
        _answerYes(state, pending, place, event, effects);
      case Decision.no:
        _answerNo(state, pending, place);
      case Decision.later:
        _applyLater(state, pending, event.at);
    }
  }

  void _answerYes(
    EngineState state,
    PendingNotice pending,
    Place? place,
    UserDecision event,
    List<Effect> effects,
  ) {
    final at = event.at;
    if (pending.purpose == NoticePurpose.wifiOn || pending.purpose == NoticePurpose.wifiOff) {
      state.blockedUntil[pending.dedupeKey] = at.add(const Duration(days: 1));
      if (_opensWifiPanel(state, pending) && !event.panelOpened) {
        effects.add(OpenWifiPanel());
      }
      state.addLog('Opened the Wi-Fi switch.');
      return;
    }
    if (pending.purpose == NoticePurpose.silentAccess) {
      state.blockedUntil[pending.dedupeKey] = at.add(const Duration(days: 1));
      if (pending.step == NoticeStep.silentPermission && !event.panelOpened) {
        effects.add(OpenNotificationPolicy());
      }
      state.addLog('Asked for permission to change the ringer.');
      return;
    }
    if (place == null) return;
    state.promptResults.add('yes');
    _trimPrompts(state);
    if (pending.purpose == NoticePurpose.moveHome) {
      for (final other in state.places) {
        if (other.kind == PlaceKind.home && other.id != place.id && other.status == MarkStatus.marked) {
          other.status = MarkStatus.rejected;
        }
      }
    }
    place.status = MarkStatus.marked;
    state.addLog('Marked ${place.label}.');
    if (pending.purpose == NoticePurpose.markSilence) {
      _applySilence(state, place, at, effects);
    }
  }

  void _answerNo(EngineState state, PendingNotice pending, Place? place) {
    if (pending.purpose == NoticePurpose.wifiOn ||
        pending.purpose == NoticePurpose.wifiOff ||
        pending.purpose == NoticePurpose.silentAccess) {
      state.blockedUntil[pending.dedupeKey] = pending.createdAt.add(const Duration(days: 30));
      return;
    }
    if (place == null) return;
    place.status = MarkStatus.rejected;
    state.promptResults.add('no');
    _trimPrompts(state);
    state.addLog('Left ${place.label} unmarked.');
  }

  void _applyLater(EngineState state, PendingNotice pending, DateTime at) {
    if (pending.purpose == NoticePurpose.wifiOn ||
        pending.purpose == NoticePurpose.wifiOff ||
        pending.purpose == NoticePurpose.silentAccess) {
      state.blockedUntil[pending.dedupeKey] = at.add(const Duration(days: 7));
      state.pending = null;
      return;
    }
    final place = state.placeById(pending.placeId);
    state.promptResults.add('later');
    _trimPrompts(state);
    if (place != null) {
      place.cooldownUntil = at.add(Duration(days: state.thresholds.cooldownDays));
      place.status = place.askCount >= state.thresholds.maxAsks ? MarkStatus.dormant : MarkStatus.cooling;
      state.addLog(place.status == MarkStatus.dormant ? 'I will stop asking about ${place.label}.' : 'I will ask about ${place.label} another time.');
    }
    state.pending = null;
  }

  void _expirePending(EngineState state, DateTime at) {
    final pending = state.pending;
    if (pending == null) return;
    if (at.isBefore(pending.expiresAt)) return;
    _applyLater(state, pending, at);
  }

  void _onUndo(EngineState state, UserUndo event, List<Effect> effects) {
    ActionRecord? target;
    for (final action in state.actions.reversed) {
      if (action.undone) continue;
      if (event.at.isBefore(action.at)) continue;
      if (event.at.difference(action.at) <= Duration(minutes: state.thresholds.undoWindowMin)) {
        target = action;
        break;
      }
    }
    if (target == null || target.action != 'silence') return;
    target.undone = true;
    final place = state.placeById(target.placeId);
    if (state.silenceApplied) _restoreSilence(state, event.at, effects);
    if (place == null) return;
    place.undoCount += 1;
    if (place.undoCount >= 2 && place.status == MarkStatus.marked) {
      place.status = MarkStatus.suspended;
      if (!place.suspendNotified) {
        place.suspendNotified = true;
        _showDone(
          state,
          event.at,
          effects,
          purpose: NoticePurpose.stopped,
          placeId: place.id,
          title: 'I will stop changing the phone here',
          body: 'You undid it twice, so this place is paused.',
          key: 'stopped:${place.id}',
        );
      }
    }
  }

  void _onManual(EngineState state, ManualRinger event, List<Effect> effects) {
    if (event.mode != RingerMode.silent && event.mode != RingerMode.vibrate) return;
    final home = _containingMarked(state, PlaceKind.home, state.thresholds.homeRadiusMax);
    if (home != null && event.mode == RingerMode.silent) {
      final mark = '${dayKey(event.at)}@${event.at.hour}';
      if (!state.quietHourMarks.contains(mark)) {
        state.quietHourMarks.add(mark);
        if (state.quietHourMarks.length > 60) {
          state.quietHourMarks.removeRange(0, state.quietHourMarks.length - 60);
        }
        final days = state.quietHourMarks.where((item) => item.endsWith('@${event.at.hour}')).length;
        if (days >= 3 && state.thresholds.quietStartHour == null) {
          state.thresholds.quietStartHour = event.at.hour;
          state.thresholds.quietEndHour = (event.at.hour + 8) % 24;
          state.addLog('Learned a quiet stretch around ${event.at.hour}:00.');
        }
      }
    }
    final quiet = _silenceTarget(state);
    final visit = state.visit;
    if (quiet == null || visit == null || visit.manualCounted) return;
    if (quiet.manualDays.contains(dayKey(event.at))) {
      visit.manualCounted = true;
      return;
    }
    visit.manualCounted = true;
    visit.candidatePlaceId = quiet.id;
    quiet.manualDays.add(dayKey(event.at));
    _maybePrompt(state, event.at, effects);
  }

  void _onCapability(EngineState state, CapabilityReport event, List<Effect> effects) {
    final couldWifi = state.capabilities.canToggleWifi;
    final couldSilent = state.capabilities.canSetSilent;
    state.capabilities = event.capabilities.clone();
    if (!couldWifi && event.capabilities.canToggleWifi) {
      state.applied.wifi = RadioDesire.leave;
    }
    if (!couldSilent && event.capabilities.canSetSilent) {
      state.blockedUntil.remove('silent-access');
      state.applied.ringer = RingerMode.unchanged;
      if (state.pending?.purpose == NoticePurpose.silentAccess) state.pending = null;
      final here = _silenceTarget(state);
      if (here != null && here.status == MarkStatus.marked) {
        _applySilence(state, here, event.at, effects);
      }
    }
    _reconcileRadios(state, event.at, effects);
    final active = state.placeById(state.activeSilencePlaceId);
    if (state.silenceApplied && active != null && event.capabilities.canSetSilent) {
      _publishPosture(state, effects, reason: 'silence', wifiActionable: false, ringerActionable: true);
    }
  }

  void _onWifi(EngineState state, WifiSample event, List<Effect> effects) {
    state.wifiAssociated = event.associated && event.bssid != null;
    state.connectedBssid = state.wifiAssociated ? event.bssid : null;
    if (event.associated && event.bssid != null) {
      final lat = event.lat ?? state.lat;
      final lon = event.lon ?? state.lon;
      final radio = _radio(state, event.bssid!, event.ssid);
      if (event.lat != null && event.lon != null) {
        radio.points.add(LatLng(event.lat!, event.lon!));
        if (radio.points.length > 12) radio.points.removeAt(0);
        radio.klass = classifyPoints(radio.points, state.thresholds);
      }
      if (state.visit != null) state.visit!.bssid = event.bssid;
      if (radio.klass == 'fixed') {
        final host = _joinableHost(state, lat, lon);
        if (host != null && !host.bssids.contains(event.bssid)) {
          host.bssids.add(event.bssid!);
        }
      }
    }
    _reconcileRadios(state, event.at, effects);
  }

  void _reconcileRadios(EngineState state, DateTime at, List<Effect> effects) {
    if (_radioFrozen(state)) {
      state.posture.wifi = RadioDesire.leave;
      state.posture.bluetooth = RadioDesire.leave;
      state.posture.frozen = true;
      _publishPosture(state, effects, reason: 'hotspot', wifiActionable: false, ringerActionable: false);
      return;
    }
    state.posture.frozen = false;
    final stay = _markedApproach(state);
    if (stay != null) {
      state.posture.wifi = RadioDesire.on;
      final wifiActionable = state.capabilities.canToggleWifi && !state.wifiAssociated;
      final changed = state.applied.wifi != RadioDesire.on;
      _publishPosture(state, effects, reason: 'arrive', wifiActionable: wifiActionable, ringerActionable: false);
      if (changed && wifiActionable) {
        _record(state, at, stay.id, 'wifiOn', RingerMode.normal);
      } else if (!state.wifiAssociated && !state.capabilities.canToggleWifi) {
        _showNeeds(
          state,
          at,
          effects,
          key: 'wifi-on:${stay.id}',
          purpose: NoticePurpose.wifiOn,
          place: stay,
          title: 'Turn on Wi-Fi?',
          body: _wifiStepBody(state),
          step: _wifiStep(state),
        );
      }
      return;
    }
    final movingFor = state.movingSince == null ? Duration.zero : at.difference(state.movingSince!);
    if (movingFor >= Duration(seconds: state.thresholds.streetMoveSec) &&
        !state.wifiAssociated &&
        !state.bluetoothInUse) {
      state.posture.wifi = RadioDesire.off;
      final actionable = state.capabilities.canToggleWifi;
      final changed = state.applied.wifi != RadioDesire.off;
      _publishPosture(state, effects, reason: 'street', wifiActionable: actionable, ringerActionable: false);
      if (changed && actionable) {
        _record(state, at, '', 'wifiOff', RingerMode.normal);
      } else if (!actionable) {
        _showNeeds(
          state,
          at,
          effects,
          key: 'wifi-off',
          purpose: NoticePurpose.wifiOff,
          title: 'Turn off Wi-Fi?',
          body: _wifiStepBody(state),
          step: _wifiStep(state),
        );
      }
      return;
    }
    if (state.bluetoothInUse) {
      state.posture.bluetooth = RadioDesire.leave;
    }
    _publishPosture(state, effects, reason: 'hold', wifiActionable: false, ringerActionable: false);
  }

  bool _radioFrozen(EngineState state) {
    if (!state.wifiAssociated || state.connectedBssid == null) return false;
    final radio = _findRadio(state, state.connectedBssid!);
    if (radio == null) return true;
    return radio.klass != 'fixed';
  }

  void _applySilence(EngineState state, Place place, DateTime at, List<Effect> effects) {
    if (place.status == MarkStatus.suspended) return;
    if (state.silenceApplied && state.activeSilencePlaceId == place.id) return;
    if (!state.capabilities.canSetSilent) {
      final canAsk = state.capabilities.canRequestSilent;
      _showNeeds(
        state,
        at,
        effects,
        key: 'silent-access',
        purpose: NoticePurpose.silentAccess,
        place: place,
        title: canAsk ? 'Allow quiet mode' : 'Use the silent switch',
        body: canAsk
            ? 'One tap allows it. After that I keep ${place.label} quiet.'
            : 'You are at ${place.label}. The side switch silences the phone.',
        step: canAsk ? NoticeStep.silentPermission : NoticeStep.none,
        immediate: true,
      );
      return;
    }
    state.ringerBeforeSilence = state.posture.ringer == RingerMode.unchanged ? RingerMode.normal : state.posture.ringer;
    state.silenceApplied = true;
    state.activeSilencePlaceId = place.id;
    state.posture.ringer = place.silenceStyle;
    place.successCount += 1;
    _publishPosture(state, effects, reason: 'silence', wifiActionable: false, ringerActionable: true);
    _record(state, at, place.id, 'silence', state.ringerBeforeSilence);
    if (place.successCount <= 2) {
      _showDone(
        state,
        at,
        effects,
        purpose: NoticePurpose.silenced,
        placeId: place.id,
        title: 'Phone is quiet',
        body: place.silenceStyle == RingerMode.vibrate
            ? '${place.label} uses vibrate. It returns when you leave.'
            : 'It returns to ringing when you leave ${place.label}.',
        key: 'silenced:${place.id}:${place.successCount}',
      );
    }
  }

  void _restoreSilence(EngineState state, DateTime at, List<Effect> effects) {
    if (!state.silenceApplied) return;
    final place = state.placeById(state.activeSilencePlaceId);
    state.silenceApplied = false;
    state.posture.ringer = state.ringerBeforeSilence == RingerMode.silent
        ? RingerMode.normal
        : state.ringerBeforeSilence;
    if (state.posture.ringer == RingerMode.unchanged) state.posture.ringer = RingerMode.normal;
    state.activeSilencePlaceId = null;
    _publishPosture(state, effects, reason: 'restore', wifiActionable: false, ringerActionable: state.capabilities.canSetSilent);
    if (place != null) {
      place.restoreNotices += 1;
      if (place.restoreNotices <= 2) {
        _showDone(
          state,
          at,
          effects,
          purpose: NoticePurpose.restored,
          placeId: place.id,
          title: 'Ringing again',
          body: 'You left ${place.label}.',
          key: 'restored:${place.id}:${place.restoreNotices}',
        );
      }
    }
  }

  void _showNeeds(
    EngineState state,
    DateTime at,
    List<Effect> effects, {
    required String key,
    required NoticePurpose purpose,
    Place? place,
    required String title,
    required String body,
    NoticeStep step = NoticeStep.none,
    bool immediate = false,
  }) {
    final until = state.blockedUntil[key];
    if (until != null && at.isBefore(until)) return;
    if (state.pending != null) return;
    if (!immediate && inQuietHours(state.thresholds, at)) return;
    if (!immediate && _withinGap(state, at)) return;
    if (state.movingSince != null && purpose == NoticePurpose.wifiOn) return;
    final notice = PendingNotice(
      id: 'need:$key:${at.millisecondsSinceEpoch}',
      kind: NoticeKind.needsYou,
      purpose: purpose,
      title: title,
      body: body,
      placeId: place?.id,
      dedupeKey: key,
      createdAt: at,
      expiresAt: at.add(Duration(minutes: state.thresholds.promptExpireMin)),
      headsUp: true,
      step: step,
    );
    state.pending = notice;
    state.lastNoticeAt = at;
    effects.add(ShowNotice(notice));
  }

  NoticeStep _wifiStep(EngineState state) {
    return state.capabilities.offersPanels ? NoticeStep.wifi : NoticeStep.none;
  }

  String _wifiStepBody(EngineState state) {
    return state.capabilities.offersPanels
        ? 'One tap opens the Wi-Fi switch.'
        : 'Open Control Center and tap Wi-Fi.';
  }

  bool _opensWifiPanel(EngineState state, PendingNotice pending) {
    if (pending.step == NoticeStep.wifi) return true;
    return state.capabilities.offersPanels &&
        (pending.purpose == NoticePurpose.wifiOn || pending.purpose == NoticePurpose.wifiOff);
  }

  void _showDone(
    EngineState state,
    DateTime at,
    List<Effect> effects, {
    required NoticePurpose purpose,
    required String? placeId,
    required String title,
    required String body,
    required String key,
  }) {
    if (state.blockedUntil.containsKey(key)) return;
    state.blockedUntil[key] = at.add(const Duration(days: 3650));
    state.lastNoticeAt = at;
    final notice = PendingNotice(
      id: 'done:$key',
      kind: NoticeKind.done,
      purpose: purpose,
      title: title,
      body: body,
      placeId: placeId,
      dedupeKey: key,
      createdAt: at,
      expiresAt: at,
      headsUp: false,
    );
    effects.add(ShowNotice(notice));
  }

  void _publishPosture(
    EngineState state,
    List<Effect> effects, {
    required String reason,
    required bool wifiActionable,
    required bool ringerActionable,
  }) {
    final wifiChanged = state.applied.wifi != state.posture.wifi || state.applied.frozen != state.posture.frozen;
    final ringerChanged = state.applied.ringer != state.posture.ringer;
    final emitWifi = wifiChanged && wifiActionable;
    final emitRinger = ringerChanged && ringerActionable;
    if (wifiChanged) {
      state.applied.wifi = state.posture.wifi;
      state.applied.frozen = state.posture.frozen;
      state.applied.bluetooth = state.posture.bluetooth;
    }
    if (emitRinger) state.applied.ringer = state.posture.ringer;
    if (emitWifi || emitRinger) {
      effects.add(
        ApplyPosture(
          state.posture.clone(),
          applyWifi: emitWifi,
          applyRinger: emitRinger,
          reason: reason,
        ),
      );
    }
  }

  void _dismissIfLeft(EngineState state, double speed, DateTime at) {
    final pending = state.pending;
    if (pending == null || speed < state.thresholds.stillMps) return;
    final place = state.placeById(pending.placeId);
    if (place == null) return;
    final reach = switch (pending.purpose) {
      NoticePurpose.wifiOn => math.max(place.radiusM, state.thresholds.approachM),
      NoticePurpose.markSilence || NoticePurpose.silentAccess => place.radiusM + state.thresholds.silenceExitPadM,
      _ => math.max(place.radiusM, 80),
    };
    if (distanceMeters(place.lat, place.lon, state.lat, state.lon) <= reach) return;
    if (pending.kind == NoticeKind.confirm) {
      place.askCount = math.max(0, place.askCount - 1);
      state.confirmsToday = math.max(0, state.confirmsToday - 1);
      place.skipAskDay = dayKey(at);
      state.pending = null;
      state.addLog('Put the question away until you are back.');
      return;
    }
    if (pending.purpose == NoticePurpose.wifiOn) {
      state.blockedUntil[pending.dedupeKey] = at.add(const Duration(hours: 12));
      state.pending = null;
    }
  }

  void _expireTemporary(EngineState state, DateTime at) {
    for (final place in state.places.where((item) => item.kind == PlaceKind.temporary && item.status == MarkStatus.marked)) {
      final away = distanceMeters(place.lat, place.lon, state.lat, state.lon) >= state.thresholds.temporaryExpireMeters;
      final seen = place.lastSeenAt;
      final stale = seen != null && at.difference(seen) >= Duration(days: state.thresholds.temporaryExpireDays);
      if (away && stale) {
        place.status = MarkStatus.rejected;
        state.addLog('Temporary base ended.');
      }
    }
  }

  void _touchSeen(EngineState state, DateTime at) {
    for (final place in state.places) {
      final reach = place.kind == PlaceKind.silence ? place.radiusM : math.max(place.radiusM, 1000);
      if (distanceMeters(place.lat, place.lon, state.lat, state.lon) <= reach) {
        place.lastSeenAt = at;
      }
    }
  }

  void _syncRegions(EngineState state, List<Effect> effects) {
    final regions = <WatchRegion>[];
    for (final place in state.places.where((item) => item.status == MarkStatus.marked)) {
      final radius = place.kind == PlaceKind.silence
          ? place.radiusM
          : math.max(place.radiusM, state.thresholds.approachM);
      regions.add(WatchRegion(id: place.id, lat: place.lat, lon: place.lon, radiusM: radius));
    }
    regions.sort((a, b) => a.id.compareTo(b.id));
    final signature = regions
        .map((region) => '${region.id}:${region.lat.toStringAsFixed(5)}:${region.radiusM.toStringAsFixed(1)}')
        .join('|');
    if (signature == state.regionSignature) return;
    state.regionSignature = signature;
    effects.add(WatchRegions(regions));
  }

  Place _join(EngineState state, PlaceKind kind, double lat, double lon, double within, String label) {
    Place? best;
    var bestDistance = within;
    for (final place in state.places) {
      if (place.kind != kind) continue;
      final distance = distanceMeters(place.lat, place.lon, lat, lon);
      if (distance <= bestDistance) {
        best = place;
        bestDistance = distance;
      }
    }
    if (best != null) return best;
    final created = Place(
      id: '${kind.name}-${lat.toStringAsFixed(3)}-${lon.toStringAsFixed(3)}',
      kind: kind,
      lat: lat,
      lon: lon,
      radiusM: state.thresholds.homeRadiusMin,
      label: label,
      samples: [LatLng(lat, lon)],
    );
    state.places.add(created);
    return created;
  }

  Place _silencePlace(
    EngineState state, {
    required String mapId,
    required String name,
    required QuietKind kind,
    required double lat,
    required double lon,
  }) {
    for (final place in state.places) {
      if (place.mapPlaceId == mapId) return place;
    }
    final created = Place(
      id: 'quiet-$mapId',
      kind: PlaceKind.silence,
      lat: lat,
      lon: lon,
      radiusM: state.thresholds.silenceRadiusM,
      label: name,
      mapPlaceId: mapId,
      quietKind: kind,
      silenceStyle: kind == QuietKind.hospital ? RingerMode.vibrate : RingerMode.silent,
      dwellRequiredSec: _dwellFor(state, kind),
    );
    state.places.add(created);
    return created;
  }

  int _dwellFor(EngineState state, QuietKind kind) {
    if (kind == QuietKind.cinema) return state.thresholds.cinemaDwellSec;
    return math.max(state.thresholds.silenceLookupSec, state.thresholds.silenceDwellSec);
  }

  int _pendingDwell(EngineState state, Visit visit) {
    final kind = visit.pendingKind;
    if (kind == null) return state.thresholds.silenceDwellSec;
    return _dwellFor(state, kind);
  }

  void _addSample(Place place, double lat, double lon, DateTime at) {
    place.samples.add(LatLng(lat, lon));
    if (place.samples.length > 40) place.samples.removeAt(0);
    place.lastSeenAt = at;
  }

  void _addDay(Place place, DateTime at) {
    final key = dayKey(at);
    if (!place.supportDays.contains(key)) place.supportDays.add(key);
  }

  void _recompute(Place place, EngineState state) {
    if (place.samples.isEmpty) return;
    var lat = 0.0;
    var lon = 0.0;
    for (final sample in place.samples) {
      lat += sample.lat;
      lon += sample.lon;
    }
    place.lat = lat / place.samples.length;
    place.lon = lon / place.samples.length;
    if (place.kind == PlaceKind.silence) {
      place.radiusM = state.thresholds.silenceRadiusM;
      return;
    }
    if (place.samples.length < 2) {
      place.radiusM = state.thresholds.homeRadiusMin;
      return;
    }
    final distances = place.samples
        .map((sample) => distanceMeters(place.lat, place.lon, sample.lat, sample.lon))
        .toList();
    place.radiusM = percentile90(distances)
        .clamp(state.thresholds.homeRadiusMin, state.thresholds.homeRadiusMax)
        .toDouble();
  }

  bool _nearHome(EngineState state, double lat, double lon) {
    for (final place in state.places) {
      if (place.kind != PlaceKind.home || place.status == MarkStatus.rejected) continue;
      if (distanceMeters(place.lat, place.lon, lat, lon) <= state.thresholds.nearHomeM) return true;
    }
    return false;
  }

  Place? _markedOf(EngineState state, PlaceKind kind) {
    for (final place in state.places) {
      if (place.kind == kind && place.status == MarkStatus.marked) return place;
    }
    return null;
  }

  Place? _markedApproach(EngineState state) {
    Place? best;
    var bestDistance = double.infinity;
    for (final place in state.places) {
      if (place.status != MarkStatus.marked) continue;
      if (place.kind != PlaceKind.home && place.kind != PlaceKind.base && place.kind != PlaceKind.temporary) {
        continue;
      }
      if (_radioInside(state, place)) return place;
      final reach = math.max(place.radiusM, state.thresholds.approachM);
      final distance = distanceMeters(place.lat, place.lon, state.lat, state.lon);
      if (distance <= reach && distance < bestDistance) {
        best = place;
        bestDistance = distance;
      }
    }
    return best;
  }

  bool _radioInside(EngineState state, Place place) {
    if (!_fixedConnection(state) || state.connectedBssid == null) return false;
    return place.bssids.contains(state.connectedBssid);
  }

  bool _fixedConnection(EngineState state) {
    final radio = state.connectedBssid == null ? null : _findRadio(state, state.connectedBssid!);
    return radio != null && radio.klass == 'fixed';
  }

  Place? _joinableHost(EngineState state, double lat, double lon) {
    Place? best;
    var bestDistance = state.thresholds.joinHomeM;
    for (final place in state.places) {
      if (place.kind != PlaceKind.home && place.kind != PlaceKind.base && place.kind != PlaceKind.temporary) {
        continue;
      }
      final distance = distanceMeters(place.lat, place.lon, lat, lon);
      if (distance <= bestDistance) {
        best = place;
        bestDistance = distance;
      }
    }
    return best;
  }

  Place? _containingMarked(EngineState state, PlaceKind kind, double reach) {
    for (final place in state.places) {
      if (place.kind != kind || place.status != MarkStatus.marked) continue;
      if (_inside(place, state.lat, state.lon, math.max(place.radiusM, reach))) return place;
    }
    return null;
  }

  Place? _silenceTarget(EngineState state) {
    final visit = state.visit;
    if (visit?.candidatePlaceId != null) return state.placeById(visit!.candidatePlaceId);
    Place? best;
    var bestDistance = 80.0;
    for (final place in state.places) {
      if (place.kind != PlaceKind.silence) continue;
      final distance = distanceMeters(place.lat, place.lon, state.lat, state.lon);
      if (distance <= bestDistance) {
        best = place;
        bestDistance = distance;
      }
    }
    return best;
  }

  bool _inside(Place place, double lat, double lon, double reach) {
    return distanceMeters(place.lat, place.lon, lat, lon) <= reach;
  }

  RadioStat _radio(EngineState state, String bssid, String? ssid) {
    final existing = _findRadio(state, bssid);
    if (existing != null) {
      existing.ssid = ssid ?? existing.ssid;
      return existing;
    }
    final created = RadioStat(bssid: bssid, ssid: ssid);
    state.radios.add(created);
    return created;
  }

  RadioStat? _findRadio(EngineState state, String bssid) {
    for (final radio in state.radios) {
      if (radio.bssid == bssid) return radio;
    }
    return null;
  }

  NearbyPlace? _pickQuiet(List<NearbyPlace> places, double lat, double lon, double maxMeters) {
    NearbyPlace? best;
    var bestDistance = maxMeters;
    for (final place in places) {
      if (place.kind == null) continue;
      final distance = distanceMeters(lat, lon, place.lat, place.lon);
      if (distance <= bestDistance) {
        best = place;
        bestDistance = distance;
      }
    }
    return best;
  }

  void _record(EngineState state, DateTime at, String placeId, String action, RingerMode previous) {
    state.actions.add(
      ActionRecord(
        id: '$action-${at.millisecondsSinceEpoch}-$placeId',
        at: at,
        placeId: placeId,
        action: action,
        previousRinger: previous,
      ),
    );
    if (state.actions.length > 40) {
      state.actions.removeRange(0, state.actions.length - 40);
    }
  }

  void _trimPrompts(EngineState state) {
    if (state.promptResults.length > 10) {
      state.promptResults.removeRange(0, state.promptResults.length - 10);
    }
  }

  void _trimCache(EngineState state, DateTime at) {
    state.lookupCache.removeWhere((_, entry) => at.difference(entry.at) > const Duration(days: 30));
  }

  bool _withinGap(EngineState state, DateTime at) {
    final last = state.lastNoticeAt;
    if (last == null) return false;
    return at.difference(last) < Duration(hours: state.thresholds.noticeGapHours);
  }

  String _cacheKey(double lat, double lon) => '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
}
