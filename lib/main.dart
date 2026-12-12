import 'package:flutter/material.dart';

import 'app/engine_controller.dart';
import 'app/sensor_binder.dart';
import 'persist/state_store.dart';
import 'places/place_directory.dart';
import 'platform/device_port.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await PreferencesStore.open();
  final controller = EngineController(
    store: store,
    places: ChainedDirectory(),
    device: MethodChannelDevice(),
  );
  runApp(ManageApp(controller: controller, bindSensors: true));
  SensorBinder().start(controller);
}
