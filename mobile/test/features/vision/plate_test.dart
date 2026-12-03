import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/emergency.dart';
import 'package:nutriguide/features/vision/domain/plate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('portion chips scale the plate total with the grams', () {
    const items = <PlateItem>[
      PlateItem(name: 'egg', grams: 100, ingredientId: 1),
      PlateItem(name: 'tomato', grams: 80, ingredientId: 2),
    ];
    expect(portionFactor(Portion.small), 0.75);
    expect(portionFactor(Portion.medium), 1);
    expect(portionFactor(Portion.large), 1.25);
    final original = totalGrams(items);
    final large = original * portionFactor(Portion.large);
    expect(scaledTotal(400, original, large), 500);
    expect(scaledTotal(null, original, large), 0);
  });

  test(
    'the urgent action and the dialer use the one emergency number',
    () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('nutriguide/settings'),
            (MethodCall call) async {
              calls.add(call);
              return null;
            },
          );
      expect(
        ambulanceActionLabel(arabic: true),
        'اتصال بالإسعاف $emergencyNumber',
      );
      expect(
        ambulanceActionLabel(arabic: false),
        'Call an ambulance $emergencyNumber',
      );
      expect(emergencyNumber, '191');
      await dialEmergency();
      expect(calls.single.method, 'dial');
      expect(calls.single.arguments, emergencyNumber);
    },
  );
}
