import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/features/client/presentation/widgets/dish_picker.dart';

void main() {
  test('a dish naming an allergy is caught (WP4.2)', () {
    expect(DishPicker.allergyIn('Masala Peanuts', ['Peanuts']), 'Peanuts');
    expect(DishPicker.allergyIn('Tomato soup', ['Tomatoes']), 'Tomatoes');
    expect(DishPicker.allergyIn('Paneer tikka', ['Peanuts', 'Gluten']), isNull);
    expect(DishPicker.allergyIn('Dal', ['']), isNull);
  });
}
