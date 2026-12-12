import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:journal/pages/tabbar_layout/tab_layout_policy.dart';
import 'package:journal/util/sp_util.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test('tab order and enabled state survive a fresh SpUtil instance', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    Get.put<SharedPreferences>(preferences);
    final first = SpUtil();

    await first.saveTabOrder(['home', 'assistant', 'profile']);
    await first.saveDisabledTabs(['activity_list', 'create_activity']);

    final restored = SpUtil();
    expect(restored.getTabOrder(), ['home', 'assistant', 'profile']);
    expect(restored.getDisabledTabs(), ['activity_list', 'create_activity']);
  });

  test('saved layout enables tabs removed from the disabled list', () {
    expect(
      shouldEnableTab(
        tabId: 'assistant',
        defaultEnabled: false,
        hasSavedLayout: true,
        disabledTabIds: {'activity_list', 'more'},
      ),
      isTrue,
    );
    expect(
      shouldEnableTab(
        tabId: 'profile',
        defaultEnabled: false,
        hasSavedLayout: true,
        disabledTabIds: {'profile'},
      ),
      isTrue,
    );
    expect(
      shouldEnableTab(
        tabId: 'assistant',
        defaultEnabled: false,
        hasSavedLayout: false,
        disabledTabIds: {},
      ),
      isFalse,
    );
  });

  test('old persisted layout versions trigger a one-time migration', () {
    expect(shouldMigrateTabLayout(1, 2), isTrue);
    expect(shouldMigrateTabLayout(2, 2), isFalse);
    expect(shouldMigrateTabLayout(3, 4), isTrue);
    expect(shouldMigrateTabLayout(4, 4), isFalse);
  });

  test('AI floating ball position is persisted', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    Get.put<SharedPreferences>(preferences);
    final service = SpUtil();

    await service.saveAiBallPosition(side: 'left', topRatio: 0.42);

    expect(service.getAiBallSide(), 'left');
    expect(service.getAiBallTopRatio(), 0.42);
  });
}
