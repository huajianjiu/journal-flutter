import 'package:journal/util/regex_util.dart';

bool isValidPhoneNumber(String value) => RegexUtil.isMobileSimple(value);

String phoneSuffix(String value) {
  return value.length == 11 ? value.substring(value.length - 4) : '';
}

String smsCodePath(String telephone) {
  return Uri(
    path: '/user/login/smsCode',
    queryParameters: {'telephone': telephone},
  ).toString();
}

String phoneLoginPath({required String telephone, required String code}) {
  return Uri(
    path: '/user/login',
    queryParameters: {
      'telephone': telephone,
      'code': code,
    },
  ).toString();
}
