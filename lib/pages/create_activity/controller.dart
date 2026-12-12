import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:journal/components/journal_toast.dart';
import 'package:journal/core/log.dart';
import 'package:journal/event_bus/event_bus.dart';
import 'package:journal/event_bus/need_refresh_data.dart';
import 'package:journal/models/activity.dart';
import 'package:journal/models/user.dart';
import 'package:journal/pages/tabbar_layout/controller.dart';
import 'package:journal/request/request.dart';
import 'package:journal/util/dialog_util.dart';

class CreateActivityController extends GetxController {
  var activityNameController = TextEditingController();

  var budgetController = TextEditingController();

  var creatorController = TextEditingController();
  RxBool isOwner = false.obs;
  CreateActivityController();

  Rx<Activity> activity = Activity.empty().obs;

  FocusNode activityNameFocusNode = FocusNode();

  _initData() {
    if (Get.arguments != null) {
      activity.value = Get.arguments;

      activity.value.activated = activity.value.activityId ==
          Get.find<LayoutController>().user.value.currentActivityId;

      isOwner.value = activity.value.userId ==
          Get.find<LayoutController>().user.value.userId;

      activityNameController.text = activity.value.activityName;
      creatorController.text = activity.value.creatorName;
      budgetController.text = (activity.value.budget ?? 0).toString();
    } else {
      activity.value = Activity.empty();
      activity.value.activated = true;
      activityNameController.text = "";
      creatorController.text = "";

      budgetController.text = "";
    }
    activityNameFocusNode.requestFocus();
    update(["createactivitypage"]);
  }

  void onTap() {}

  @override
  void onInit() {
    super.onInit();
    Log().d("create activity onInit");
  }

  @override
  void onReady() {
    super.onReady();
    Log().d("create activity onReady");
    _initData();
  }

  void updateActivated(bool newValue) {
    activity.value.activated = newValue;
    // 如果不是自己的账本，则修改用户当前的账本
    if (!isOwner.value) {
      User user = Get.find<LayoutController>().user.value;

      user.currentActivityId = activity.value.activityId;
      HttpRequest.request(Method.patch, "/user", params: {
        "userId": user.userId,
        "currentActivityId": user.currentActivityId
      }, success: (data) {
        eventBus.fire(const NeedRefreshData(
            refreshChartsList: true,
            refreshActivityList: true,
            refreshCurrentActivity: true));
      });
    }
    update(["createactivitypage"]);
  }

  void createActivity(context) {
    final activityName = activityNameController.text.trim();
    if (activityName.isEmpty) {
      JournalToast.showError(context, "请输入名称");
      return;
    }

    if (budgetController.text.trim().isEmpty) {
      JournalToast.showError(context, "请输入预算金额");
      return;
    }
    final budget = num.tryParse(budgetController.text.trim());
    if (budget == null || budget <= 0) {
      JournalToast.showError(context, "预算金额必须大于 0");
      return;
    }
    activity.value.budget = budget;

    // 账本名称
    activity.value.activityName = activityName;
    activity.value.activated = true;

    JournalToast.showLoading(context, text: "处理中");

    // 创建
    if (activity.value.activityId == "") {
      HttpRequest.request(Method.post, "/activity",
          params: activity.value.toJson(), success: (data) {
        JournalToast.dismiss();
        if (data is Map) {
          try {
            _applyCreatedActivity(Map<String, dynamic>.from(data));
            if (activity.value.activityId.isNotEmpty &&
                Get.isRegistered<LayoutController>()) {
              Get.find<LayoutController>().user.value.currentActivityId =
                  activity.value.activityId;
            }
          } catch (error) {
            Log().d("创建账本响应回填失败: $error");
          }
        }
        eventBus.fire(const NeedRefreshData(
            refreshChartsList: true,
            refreshActivityList: true,
            refreshCurrentActivity: true));
        if (context.mounted) {
          JournalToast.showSuccess(context, "创建成功");
          Get.back(result: true);
        }
      }, fail: (code, msg) {
        JournalToast.dismiss();
        if (context.mounted) {
          JournalToast.showError(context, msg);
        }
        Log().d(msg.toString());
      });
    } else {
      print("patch activity: ${activity.value.toJson()}");
      // 更新
      HttpRequest.request(Method.patch, "/activity",
          params: activity.value.toJson(), success: (data) {
        Log().d(data.toString());
        JournalToast.dismiss();
        JournalToast.showSuccess(context, "更新成功");
        Get.find<LayoutController>().user.value.currentActivityId =
            activity.value.activityId;
        eventBus.fire(const NeedRefreshData(
            refreshChartsList: true,
            refreshActivityList: true,
            refreshCurrentActivity: true));
        JournalToast.dismiss();
        JournalToast.showSuccess(context, "修改成功");
        Get.back(result: true);
      }, fail: (code, msg) {
        JournalToast.dismiss();
        if (context.mounted) {
          JournalToast.showError(context, msg);
        }
        Log().d(msg.toString());
      });
    }
  }

  void _applyCreatedActivity(Map<String, dynamic> data) {
    activity.value = mergeCreatedActivityResponse(activity.value, data);
  }

  @override
  void onClose() {
    super.onClose();
    // Get.find<ActivityListController>().fetchSelfActivityList();
    activity.value = Activity.empty();
  }

  void deleteActivity(context) {
    HttpRequest.request(Method.delete, "/activity/${activity.value.activityId}",
        success: (data) {
      Get.back();
      Get.back();

      eventBus.fire(const NeedRefreshData(
          refreshChartsList: true,
          refreshActivityList: true,
          refreshCurrentActivity: true));
    }, fail: (code, msg) {
      JournalToast.showError(context, msg);
    });
  }

  void exitActivity(context) {
    JournalDialog.show(context, title: "确认退出账本吗？", onConfirm: () {
      HttpRequest.request(
        Method.post,
        "/activity/exit/${activity.value.activityId}",
        success: (d) {
          // JournalDialog 已自动关闭，这里只退出账本页面。
          Get.back();
          eventBus.fire(const NeedRefreshData(
              refreshChartsList: true,
              refreshActivityList: true,
              refreshCurrentActivity: true));
        },
        fail: (code, msg) {
          Log().d(msg.toString());
          JournalToast.showError(context, msg);
        },
      );
    });
  }

  void updateBudgetType(String newValue) {
    activity.value.budgetType = newValue;
    update(["createactivitypage"]);
  }
}

Activity mergeCreatedActivityResponse(
    Activity current, Map<String, dynamic> data) {
  final activityId = data['activityId'];
  if (activityId is! String || activityId.isEmpty) return current;

  current.activityId = activityId;
  final userId = data['userId'];
  if (userId is String && userId.isNotEmpty) {
    current.userId = userId;
  }
  final remainingBudget = data['remainingBudget'];
  if (remainingBudget is num) {
    current.remainingBudget = remainingBudget;
  }
  final createTime = data['createTime'];
  if (createTime is String) {
    current.createTime = createTime;
  }
  final creatorName = data['creatorName'];
  if (creatorName is String) {
    current.creatorName = creatorName;
  }
  return current;
}
