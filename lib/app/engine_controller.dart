import 'package:flutter/foundation.dart';

import '../engine/engine.dart';
import '../engine/models.dart';
import '../persist/state_store.dart';
import '../places/place_directory.dart';
import '../platform/device_port.dart';

class EngineController extends ChangeNotifier {
  EngineController({
    required StateStore store,
    DateTime Function()? clock,
    PlaceDirectory? places,
    DevicePort? device,
  }) : _store = store,
       _clock = clock ?? DateTime.now,
       _places = places,
       _device = device;

  final StateStore _store;
  final DateTime Function() _clock;
  final PlaceDirectory? _places;
  final DevicePort? _device;
  final Engine _engine = Engine();

  EngineState state = EngineState.initial();
  bool locationGranted = false;
  bool ready = false;
  List<Effect> lastEffects = const [];

  Future<void> start() async {
    state = await _store.load();
    ready = true;
    notifyListeners();
    await ingest(AppResume(_clock()));
    await _readDevice();
    _device?.listenForNoticeTaps(_completeNoticeTap);
    await _consumeNoticeTap();
  }

  Future<void> _consumeNoticeTap() async {
    final id = await _device?.consumeNoticeTap();
    if (id != null) await _completeNoticeTap(id);
  }

  Future<void> _completeNoticeTap(String noticeId) async {
    if (state.pending?.id != noticeId) return;
    await ingest(
      UserDecision(at: _clock(), noticeId: noticeId, decision: Decision.yes, panelOpened: true),
    );
  }

  Future<void> ingest(EngineEvent event) async {
    final result = _engine.step(state, event);
    state = result.state;
    lastEffects = result.effects;
    await _store.save(state);
    notifyListeners();
    for (final effect in result.effects) {
      await _perform(effect);
    }
  }

  Future<void> decide(Decision decision) async {
    final pending = state.pending;
    if (pending == null) return;
    await ingest(UserDecision(at: _clock(), noticeId: pending.id, decision: decision));
  }

  Future<void> undo() => ingest(UserUndo(_clock()));

  void setLocationGranted(bool granted) {
    locationGranted = granted;
    notifyListeners();
  }

  Future<void> _readDevice() async {
    final device = _device;
    if (device == null) return;
    final snapshot = await device.read();
    await ingest(
      CapabilityReport(
        at: _clock(),
        capabilities: DeviceCapabilities(
          canToggleWifi: snapshot.canToggleWifi,
          canToggleBluetooth: snapshot.canToggleBluetooth,
          canSetSilent: snapshot.canSetSilent,
          offersPanels: snapshot.offersPanels,
          canRequestSilent: snapshot.canRequestSilent,
        ),
      ),
    );
    if (snapshot.wifiAssociated || snapshot.bluetoothInUse) {
      await ingest(
        WifiSample(
          at: _clock(),
          associated: snapshot.wifiAssociated,
          bssid: snapshot.bssid,
          ssid: snapshot.ssid,
          lat: state.lat == 0 ? null : state.lat,
          lon: state.lon == 0 ? null : state.lon,
        ),
      );
      if (snapshot.bluetoothInUse) {
        await ingest(BluetoothSample(at: _clock(), audioOrCarConnected: true));
      }
    }
  }

  Future<void> _perform(Effect effect) async {
    final device = _device;
    if (effect is ShowNotice && device != null) {
      await device.showNotice(
        title: effect.notice.title,
        body: effect.notice.body,
        headsUp: effect.notice.headsUp,
        step: effect.notice.step.name,
        label: effect.notice.actionLabel,
        noticeId: effect.notice.id,
      );
    } else if (effect is ApplyPosture && device != null && effect.applyRinger) {
      await device.applyRinger(effect.posture.ringer);
    } else if (effect is OpenWifiPanel && device != null) {
      await device.openWifiPanel();
    } else if (effect is OpenNotificationPolicy && device != null) {
      await device.openNotificationPolicy();
    } else if (effect is RequestPlaceLookup) {
      final places = _places;
      if (places == null) return;
      final found = await places.nearby(effect.lat, effect.lon);
      await ingest(PlacesFound(at: _clock(), lat: effect.lat, lon: effect.lon, places: found));
    }
  }
}
