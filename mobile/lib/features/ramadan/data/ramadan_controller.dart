import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/dio_provider.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/session_controller.dart';
import '../domain/ramadan.dart';

const _enabledKey = 'ng.ramadan.enabled';
const _suhoorKey = 'ng.ramadan.suhoor';
const _iftarKey = 'ng.ramadan.iftar';

/// `PUT /me/ramadan-mode` and the flag in `GET /me/profile`.
class RamadanApi {
  RamadanApi(this._dio);

  final Dio _dio;

  Future<bool> set({required bool enabled}) async {
    final response = await _dio.put<Object>(
      '/api/v1/me/ramadan-mode',
      data: <String, Object>{'enabled': enabled},
    );
    final data = response.data;
    if (data is! Map || data['enabled'] is! bool) {
      throw const FormatException('ramadan mode');
    }
    return data['enabled'] as bool;
  }

  Future<bool> current() async {
    final response = await _dio.get<Object>('/api/v1/me/profile');
    final data = response.data;
    final profile = data is Map ? data['profile'] : null;
    return profile is Map && profile['ramadan_mode'] == true;
  }
}

final ramadanApiProvider = Provider<RamadanApi>((ref) {
  return RamadanApi(ref.watch(dioProvider));
});

final ramadanProvider = NotifierProvider<RamadanController, RamadanSettings>(
  RamadanController.new,
);

/// The switch follows the server; the two times stay on the phone.
class RamadanController extends Notifier<RamadanSettings> {
  final _loaded = Completer<void>();

  @override
  RamadanSettings build() {
    ref.listen(sessionControllerProvider, (SessionState? _, SessionState next) {
      if (next is SignedOut) {
        unawaited(_clear());
      }
    });
    unawaited(_load());
    return const RamadanSettings();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) {
        return;
      }
      state = RamadanSettings(
        enabled: prefs.getBool(_enabledKey) ?? false,
        suhoorMinutes: prefs.getInt(_suhoorKey) ?? defaultSuhoorMinutes,
        iftarMinutes: prefs.getInt(_iftarKey) ?? defaultIftarMinutes,
      );
    } on Object {
      // Defaults until the next change.
    } finally {
      if (!_loaded.isCompleted) {
        _loaded.complete();
      }
    }
  }

  /// Reads the server flag; keeps the cached one offline.
  Future<void> refresh() async {
    await _loaded.future;
    try {
      final enabled = await ref.read(ramadanApiProvider).current();
      if (ref.mounted && enabled != state.enabled) {
        await _store(state.copyWith(enabled: enabled));
      }
    } on Object {
      // Offline: the cached flag stays.
    }
  }

  /// Saves on the server first; throws when it cannot.
  Future<void> setEnabled({required bool enabled}) async {
    final saved = await ref.read(ramadanApiProvider).set(enabled: enabled);
    await _store(state.copyWith(enabled: saved));
  }

  Future<void> setTimes({int? suhoorMinutes, int? iftarMinutes}) => _store(
    state.copyWith(suhoorMinutes: suhoorMinutes, iftarMinutes: iftarMinutes),
  );

  Future<void> _store(RamadanSettings next) async {
    await _loaded.future;
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, next.enabled);
      await prefs.setInt(_suhoorKey, next.suhoorMinutes);
      await prefs.setInt(_iftarKey, next.iftarMinutes);
    } on Object {
      // Applies until the process ends.
    }
  }

  Future<void> _clear() async {
    state = const RamadanSettings();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in <String>[_enabledKey, _suhoorKey, _iftarKey]) {
        await prefs.remove(key);
      }
    } on Object {
      // Cleared with the next change.
    }
  }
}
