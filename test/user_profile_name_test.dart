import 'package:devops_quiz/services/user_profile_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline display names are private to the signed-in account', () async {
    SharedPreferences.setMockInitialValues({});
    await UserProfileService.loadNames();
    await UserProfileService.rememberName('first', '  नयन कुमार  ');
    await UserProfileService.rememberName('first', '');
    await UserProfileService.loadNames();
    expect(UserProfileService.nameForAccount('first', null), 'नयन कुमार');
    expect(UserProfileService.nameForAccount('first', 'New name'), 'New name');
    expect(UserProfileService.nameForAccount('second', null), isNull);
    expect(UserProfileService.nameForAccount(null, null), isNull);
  });
}