import 'package:flutter_test/flutter_test.dart';
import 'package:journal/pages/login/phone_login.dart';

void main() {
  test('phone login validates mainland mobile numbers', () {
    expect(isValidPhoneNumber('15239942355'), isTrue);
    expect(isValidPhoneNumber('1523994235'), isFalse);
    expect(isValidPhoneNumber('user@example.com'), isFalse);
    expect(isValidPhoneNumber(''), isFalse);
  });

  test('verification copy uses the phone suffix', () {
    expect(phoneSuffix('15239942355'), '2355');
    expect(phoneSuffix('152399'), '');
  });

  test('phone login keeps the existing SMS and login contracts', () {
    final sms = Uri.parse(smsCodePath('15239942355'));
    final login = Uri.parse(
      phoneLoginPath(telephone: '15239942355', code: '1234'),
    );

    expect(sms.path, '/user/login/smsCode');
    expect(sms.queryParameters, {'telephone': '15239942355'});
    expect(login.path, '/user/login');
    expect(login.queryParameters, {
      'telephone': '15239942355',
      'code': '1234',
    });
    expect(sms.toString(), isNot(contains('email')));
    expect(login.toString(), isNot(contains('email')));
  });
}
