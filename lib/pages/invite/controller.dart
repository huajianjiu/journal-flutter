import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/core/log.dart';
import 'package:journal/models/activity.dart';
import 'package:journal/request/request.dart';

class InviteController extends GetxController {
  InviteController();
  Rx<Activity> activity = Activity.empty().obs;
  Timer? _refreshTimer;
  bool _refreshing = false;

  _initData() {
    activity.value = Get.arguments;
    update(["invite"]);
  }

  void onTap() {}

  // @override
  // void onInit() {
  //   super.onInit();
  // }

  @override
  void onReady() {
    super.onReady();
    _initData();
    refreshMembers();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => refreshMembers(),
    );
  }

  Future<void> refreshMembers() async {
    final activityId = activity.value.activityId;
    if (_refreshing || activityId.isEmpty) return;
    _refreshing = true;
    try {
      final response = await HttpRequest.request<dynamic>(
        Method.get,
        '/activity/search/$activityId',
      );
      if (response is! Map || response['code'] != 0) return;
      final data = response['data'];
      if (data is Map) {
        activity.value = Activity.fromJson(Map<String, dynamic>.from(data));
        update(["invite"]);
      }
    } catch (error) {
      Log().d("刷新邀请成员失败: $error");
    } finally {
      _refreshing = false;
    }
  }

  void copyInviteCode(BuildContext context) {
    // copy
    Clipboard.setData(ClipboardData(
        text: "快来和我一起用【好享记账】吧，我的邀请码是：${activity.value.activityId}"));

    JournalToast.show(context, "复制成功");
  }

  @override
  void onClose() {
    _refreshTimer?.cancel();
    super.onClose();
  }
}
