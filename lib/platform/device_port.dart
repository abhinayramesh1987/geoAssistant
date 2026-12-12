import 'package:flutter/services.dart';

import '../engine/models.dart';

class DeviceSnapshot {
  const DeviceSnapshot({
    required this.canToggleWifi,
    required this.canToggleBluetooth,
    required this.canSetSilent,
    required this.offersPanels,
    required this.canRequestSilent,
    required this.wifiAssociated,
    this.bssid,
    this.ssid,
    required this.bluetoothInUse,
  });

  final bool canToggleWifi;
  final bool canToggleBluetooth;
  final bool canSetSilent;
  final bool offersPanels;
  final bool canRequestSilent;
  final bool wifiAssociated;
  final String? bssid;
  final String? ssid;
  final bool bluetoothInUse;
}

abstract class DevicePort {
  Future<DeviceSnapshot> read();
  Future<void> applyRinger(RingerMode mode);
  Future<void> openWifiPanel();
  Future<void> openNotificationPolicy();
  Future<void> showNotice({
    required String title,
    required String body,
    required bool headsUp,
    required String step,
    required String label,
    required String noticeId,
  });

  Future<String?> consumeNoticeTap();

  void listenForNoticeTaps(void Function(String noticeId) onTap) {}
}

class MethodChannelDevice implements DevicePort {
  MethodChannelDevice({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('in.coder.managemobile/device');

  final MethodChannel _channel;

  @override
  Future<DeviceSnapshot> read() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('read');
      return DeviceSnapshot(
        canToggleWifi: raw?['canToggleWifi'] == true,
        canToggleBluetooth: raw?['canToggleBluetooth'] == true,
        canSetSilent: raw?['canSetSilent'] == true,
        offersPanels: raw?['offersPanels'] == true,
        canRequestSilent: raw?['canRequestSilent'] == true,
        wifiAssociated: raw?['wifiAssociated'] == true,
        bssid: raw?['bssid'] as String?,
        ssid: raw?['ssid'] as String?,
        bluetoothInUse: raw?['bluetoothInUse'] == true,
      );
    } catch (_) {
      return const DeviceSnapshot(
        canToggleWifi: false,
        canToggleBluetooth: false,
        canSetSilent: false,
        offersPanels: false,
        canRequestSilent: false,
        wifiAssociated: false,
        bluetoothInUse: false,
      );
    }
  }

  @override
  Future<void> applyRinger(RingerMode mode) async {
    try {
      await _channel.invokeMethod('applyRinger', {'mode': mode.name});
    } catch (_) {}
  }

  @override
  Future<void> openWifiPanel() async {
    try {
      await _channel.invokeMethod('openWifiPanel');
    } catch (_) {}
  }

  @override
  Future<void> openNotificationPolicy() async {
    try {
      await _channel.invokeMethod('openNotificationPolicy');
    } catch (_) {}
  }

  @override
  Future<void> showNotice({
    required String title,
    required String body,
    required bool headsUp,
    required String step,
    required String label,
    required String noticeId,
  }) async {
    try {
      await _channel.invokeMethod('showNotice', {
        'title': title,
        'body': body,
        'headsUp': headsUp,
        'step': step,
        'label': label,
        'noticeId': noticeId,
      });
    } catch (_) {}
  }

  @override
  Future<String?> consumeNoticeTap() async {
    try {
      return await _channel.invokeMethod<String>('consumeNoticeTap');
    } catch (_) {
      return null;
    }
  }

  @override
  void listenForNoticeTaps(void Function(String noticeId) onTap) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'noticeTapped' && call.arguments is String) {
        onTap(call.arguments as String);
      }
    });
  }
}
