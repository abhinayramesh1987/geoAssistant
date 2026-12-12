import 'dart:math' as math;

import 'geo.dart';
import 'models.dart';

class TodayView {
  const TodayView({
    required this.title,
    required this.subtitle,
    required this.mood,
    required this.ring,
    required this.wifi,
    required this.bluetooth,
  });

  final String title;
  final String subtitle;
  final Mood mood;
  final String ring;
  final String wifi;
  final String bluetooth;
}

TodayView buildToday(EngineState state) {
  final ring = _ringLabel(state);
  final wifi = _wifiLabel(state);
  final bluetooth = state.bluetoothInUse ? 'In use' : 'As is';
  if (state.safeMode) {
    return TodayView(
      title: 'Paused',
      subtitle: 'Saved data is from a newer app, so nothing will change.',
      mood: Mood.paused,
      ring: ring,
      wifi: wifi,
      bluetooth: bluetooth,
    );
  }
  if (state.silenceApplied) {
    final place = state.placeById(state.activeSilencePlaceId);
    return TodayView(
      title: 'Keeping quiet',
      subtitle: place == null ? 'The phone stays quiet until you leave.' : place.label,
      mood: Mood.quiet,
      ring: ring,
      wifi: wifi,
      bluetooth: bluetooth,
    );
  }
  final here = _here(state);
  if (here?.kind == PlaceKind.home) {
    return TodayView(
      title: 'Home',
      subtitle: 'Wi-Fi can stay awake while you are here.',
      mood: Mood.home,
      ring: ring,
      wifi: wifi,
      bluetooth: bluetooth,
    );
  }
  if (here?.kind == PlaceKind.base || here?.kind == PlaceKind.temporary) {
    return TodayView(
      title: 'Usual place',
      subtitle: here!.label,
      mood: Mood.usual,
      ring: ring,
      wifi: wifi,
      bluetooth: bluetooth,
    );
  }
  if (state.movingSince != null) {
    return TodayView(
      title: 'Out',
      subtitle: state.posture.frozen
          ? 'A portable network is connected, so the radios stay as they are.'
          : 'Moving. Home rules wait until you arrive.',
      mood: Mood.out,
      ring: ring,
      wifi: wifi,
      bluetooth: bluetooth,
    );
  }
  if (state.visit != null) {
    return TodayView(
      title: 'Noticing',
      subtitle: 'Learning this place quietly.',
      mood: Mood.learning,
      ring: ring,
      wifi: wifi,
      bluetooth: bluetooth,
    );
  }
  return TodayView(
    title: 'Ready',
    subtitle: 'I will ask before I mark a place.',
    mood: Mood.ready,
    ring: ring,
    wifi: wifi,
    bluetooth: bluetooth,
  );
}

String statusLabel(MarkStatus status) {
  return switch (status) {
    MarkStatus.marked => 'Marked',
    MarkStatus.shadow => 'Learning',
    MarkStatus.cooling => 'Not now',
    MarkStatus.dormant => 'Left alone',
    MarkStatus.rejected => 'Skipped',
    MarkStatus.suspended => 'Paused',
  };
}

String _ringLabel(EngineState state) {
  return switch (state.posture.ringer) {
    RingerMode.silent => 'Quiet',
    RingerMode.vibrate => 'Vibrate',
    RingerMode.normal || RingerMode.unchanged => 'Ringing',
  };
}

String _wifiLabel(EngineState state) {
  if (state.posture.frozen) return 'Left alone';
  return switch (state.posture.wifi) {
    RadioDesire.on => 'Want on',
    RadioDesire.off => 'Want off',
    RadioDesire.leave => 'As is',
  };
}

Place? _here(EngineState state) {
  Place? best;
  var bestDistance = double.infinity;
  for (final place in state.places) {
    if (place.status != MarkStatus.marked) continue;
    if (place.kind == PlaceKind.silence) continue;
    final reach = math.max(place.radiusM, 40);
    final distance = distanceMeters(place.lat, place.lon, state.lat, state.lon);
    if (distance <= reach && distance < bestDistance) {
      best = place;
      bestDistance = distance;
    }
  }
  return best;
}
