import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/features/plan/presentation/plan_format.dart';

void main() {
  test('salt is sodium x 2.5, in grams', () {
    expect(saltGramsFromSodiumMg(2000), 5);
    expect(saltGramsFromSodiumMg(2300), closeTo(5.75, 1e-9));
    expect(saltGramsFromSodiumMg(400), 1);
    expect(saltGramsFromSodiumMg(0), 0);
  });
}
