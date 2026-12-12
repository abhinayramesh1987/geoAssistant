import 'package:manage_mobile/engine/engine.dart';
import 'package:manage_mobile/engine/geo.dart';
import 'package:manage_mobile/engine/models.dart';

class Script {
  final Engine engine = Engine();
  EngineState state = EngineState.initial();
  List<Effect> effects = const [];

  StepResult send(EngineEvent event) {
    final result = engine.step(state, event);
    state = result.state;
    effects = result.effects;
    return result;
  }

  void enable({
    DateTime? at,
    bool wifi = false,
    bool silent = false,
    bool bluetooth = false,
    bool panels = false,
    bool requestSilent = false,
  }) {
    send(
      CapabilityReport(
        at: at ?? DateTime(2026, 1, 1, 8),
        capabilities: DeviceCapabilities(
          canToggleWifi: wifi,
          canToggleBluetooth: bluetooth,
          canSetSilent: silent,
          offersPanels: panels,
          canRequestSilent: requestSilent,
        ),
      ),
    );
  }

  void still(DateTime at, double lat, double lon, {double accuracy = 10, double speed = 0, bool charging = false}) {
    send(MotionSample(at: at, lat: lat, lon: lon, accuracyM: accuracy, speedMps: speed, charging: charging));
  }

  void nights(int count, {double lat = 12.9716, double lon = 77.5946, DateTime? firstMorning}) {
    var morning = firstMorning ?? DateTime(2026, 1, 6, 8, 30);
    for (var i = 0; i < count; i++) {
      final start = DateTime(morning.year, morning.month, morning.day).subtract(const Duration(days: 1)).add(const Duration(hours: 23));
      still(start, lat, lon, charging: true);
      still(morning, lat, lon, charging: true);
      morning = morning.add(const Duration(days: 1));
    }
  }

  Place? place(PlaceKind kind) {
    for (final item in state.places) {
      if (item.kind == kind) return item;
    }
    return null;
  }

  List<T> of<T>() => effects.whereType<T>().toList();
}

LatLng shifted(double lat, double lon, double northMeters) {
  final guess = offsetMeters(lat, lon, northMeters, 0);
  final actual = distanceMeters(lat, lon, guess.lat, guess.lon);
  if (actual == 0) return guess;
  return offsetMeters(lat, lon, northMeters * northMeters / actual, 0);
}

DateTime nextWeekday(DateTime seed) {
  var day = DateTime(seed.year, seed.month, seed.day);
  while (day.weekday > DateTime.friday) {
    day = day.add(const Duration(days: 1));
  }
  return day;
}
