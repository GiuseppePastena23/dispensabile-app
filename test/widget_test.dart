import 'package:flutter_test/flutter_test.dart';

import 'package:dispensabile/format.dart';

void main() {
  test('formatta grammi e litri', () {
    expect(gramsText(360), '360 g');
    expect(gramsText(1500), '1,5 kg');
    expect(mlText(2000), '2 L');
  });

  test('conosce i pasti', () {
    expect(mealName('pranzo'), 'Pranzo');
    expect(mealName('altro'), 'Pasto');
  });
}
