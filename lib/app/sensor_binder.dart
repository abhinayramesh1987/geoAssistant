import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../engine/engine.dart';
import 'engine_controller.dart';

class SensorBinder {
  StreamSubscription<Position>? _subscription;

  Future<void> start(EngineController controller) async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    final granted = permission == LocationPermission.always || permission == LocationPermission.whileInUse;
    controller.setLocationGranted(granted);
    if (Platform.isAndroid) {
      try {
        await const MethodChannel('in.coder.managemobile/device').invokeMethod('requestNotices');
      } catch (_) {}
    }
    if (!granted) return;
    final settings = Platform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.medium,
            distanceFilter: 30,
            intervalDuration: const Duration(seconds: 20),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Manage is nearby',
              notificationText: 'Learning home, work, and quiet places.',
              notificationChannelName: 'Place learning',
            ),
          )
        : AppleSettings(
            accuracy: LocationAccuracy.medium,
            distanceFilter: 30,
            allowBackgroundLocationUpdates: true,
            showBackgroundLocationIndicator: true,
            activityType: ActivityType.other,
          );
    _subscription = Geolocator.getPositionStream(locationSettings: settings).listen((position) {
      final speed = position.speed < 0 ? 0.0 : position.speed;
      controller.ingest(
        MotionSample(
          at: DateTime.now(),
          lat: position.latitude,
          lon: position.longitude,
          accuracyM: position.accuracy,
          speedMps: speed,
          charging: false,
        ),
      );
    });
  }

  Future<void> stop() async {
    await _subscription?.cancel();
  }
}
