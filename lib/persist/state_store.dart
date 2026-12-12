import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../engine/codec.dart';
import '../engine/models.dart';

abstract class StateStore {
  Future<EngineState> load();
  Future<void> save(EngineState state);
  String? get corruptCopy;
}

class MemoryStore implements StateStore {
  MemoryStore({this.raw});

  String? raw;
  @override
  String? corruptCopy;
  bool untouched = false;

  @override
  Future<EngineState> load() async {
    final document = decodeStored(raw);
    if (document.corruptRaw != null) {
      corruptCopy = document.corruptRaw;
      raw = null;
    }
    untouched = document.leaveStoredRawUntouched;
    return document.state ?? EngineState.initial();
  }

  @override
  Future<void> save(EngineState state) async {
    if (state.persistLocked || untouched) return;
    raw = jsonEncode(encodeState(state));
  }
}

class PreferencesStore implements StateStore {
  PreferencesStore(this._preferences);

  static const stateKey = 'engine.state';
  static const corruptKey = 'engine.state.corrupt';

  final SharedPreferences _preferences;
  bool _untouched = false;
  @override
  String? corruptCopy;

  static Future<PreferencesStore> open() async {
    return PreferencesStore(await SharedPreferences.getInstance());
  }

  @override
  Future<EngineState> load() async {
    final document = decodeStored(_preferences.getString(stateKey));
    if (document.corruptRaw != null) {
      corruptCopy = document.corruptRaw;
      await _preferences.setString(corruptKey, document.corruptRaw!);
      await _preferences.remove(stateKey);
    }
    _untouched = document.leaveStoredRawUntouched;
    return document.state ?? EngineState.initial();
  }

  @override
  Future<void> save(EngineState state) async {
    if (state.persistLocked || _untouched) return;
    await _preferences.setString(stateKey, jsonEncode(encodeState(state)));
  }
}
