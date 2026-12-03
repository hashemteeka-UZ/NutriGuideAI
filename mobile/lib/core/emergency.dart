import 'package:flutter/services.dart';

/// The emergency number dialled from an urgent reading. Libya uses 191.
/// Override at build time with `--dart-define=EMERGENCY_NUMBER=...`.
const emergencyNumber = String.fromEnvironment(
  'EMERGENCY_NUMBER',
  defaultValue: '191',
);

/// The notification action, in the user's language, including the number.
String ambulanceActionLabel({required bool arabic}) {
  final number = emergencyNumber;
  return arabic ? 'اتصال بالإسعاف $number' : 'Call an ambulance $number';
}

/// Opens the phone dialer for [emergencyNumber]. It does not place the call.
Future<void> dialEmergency([
  MethodChannel channel = const MethodChannel('nutriguide/settings'),
]) {
  return channel.invokeMethod<void>('dial', emergencyNumber);
}
