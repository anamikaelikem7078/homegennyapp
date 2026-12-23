import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/core/exceptions/exception_handler.dart';

void main() {
  test('server field paths read as words (WP4.5)', () {
    expect(ExceptionHandler.humanize('medications[0].dose is required'), 'Medicine 1: dose is required');
    expect(ExceptionHandler.humanize('requirements.patient_age is required.'), 'patient age is required.');
    expect(ExceptionHandler.humanize('Please choose the date the staff should come.'), 'Please choose the date the staff should come.');
    expect(ExceptionHandler.humanize('vitals[2].times[0] must be HH:mm'), 'Reading 3: Times 1: must be HH:mm');
  });
}
