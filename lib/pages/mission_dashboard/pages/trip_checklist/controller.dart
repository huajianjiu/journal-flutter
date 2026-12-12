import 'dart:developer' as developer;

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/models/trip_item.dart';
import 'package:journal/models/trip.dart';
import 'package:journal/models/item_library_model.dart';
import 'package:journal/pages/mission_dashboard/controller.dart';
import 'package:journal/services/checklist_api_client.dart';

class TripListController extends GetxController {
  final ChecklistApiClient _checklistApiClient;

  TripListController({ChecklistApiClient? checklistApiClient})
      : _checklistApiClient = checklistApiClient ?? ChecklistApiClient();

  final RxString searchQuery = "".obs;
  final TextEditingController searchController = TextEditingController();

  void clearSearch() {
    searchController.clear();
    searchQuery.value = "";
  }

  final RxList<Trip> allTrips = <Trip>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isCreating = false.obs;
  final RxBool isUpdating = false.obs;
  final RxSet<int> deletingIds = <int>{}.obs;
  final RxSet<int> switchingIds = <int>{}.obs;

  EasyRefreshController easyRefreshController = EasyRefreshController();

  @override
  void onInit() {
    super.onInit();
    fetchTrips();
  }

  // --- 1. 获取行程列表 ---
  Future<void> fetchTrips() async {
    isLoading.value = true;
    try {
      allTrips.assignAll(await _checklistApiClient.listTrips());
      update(["trip_list"]);
    } on ChecklistApiException catch (e) {
      developer.log("获取行程失败: ${e.message}");
    } catch (e) {
      developer.log("获取行程失败: $e");
    } finally {
      isLoading.value = false;
    }
  }

  List<Trip> get displayTrips {
    var list = allTrips.toList();
    if (searchQuery.value.isNotEmpty) {
      list = list
          .where((item) => (item.name)
              .toLowerCase()
              .contains(searchQuery.value.toLowerCase()))
          .toList();
    }
    // 默认把当前行程排在最前面
    list.sort(
        (a, b) => a.isCurrent == b.isCurrent ? 0 : (a.isCurrent ? -1 : 1));
    return list;
  }

  // --- 2. 行程的 CRUD 操作 ---
  Future<void> addTrip(String name, BuildContext context) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      JournalToast.showError(context, "请输入清单名称");
      return;
    }
    if (isCreating.value) return;
    isCreating.value = true;
    try {
      JournalToast.showLoading(context, text: "创建中...");
      await _checklistApiClient.createTrip(normalizedName);
      await fetchTrips();
      JournalToast.dismiss();
      if (context.mounted) {
        Get.back();
        JournalToast.showSuccess(context, "清单已创建");
      }
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, e.message);
      }
    } catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, "创建清单失败，请稍后重试");
      }
    } finally {
      isCreating.value = false;
    }
  }

  Future<bool> updateTrip(Trip trip, BuildContext context,
      {bool showToast = true}) async {
    if (isUpdating.value) return false;
    isUpdating.value = true;
    try {
      if (showToast) JournalToast.showLoading(context, text: "保存中...");
      final updated = await _checklistApiClient.updateTrip(trip);
      final index = allTrips.indexWhere((e) => e.id == updated.id);
      if (index != -1) {
        allTrips[index] = updated;
      }
      allTrips.refresh();
      JournalToast.dismiss();
      if (showToast && context.mounted) {
        JournalToast.showSuccess(context, "已更新");
      }
      _refreshMissionChecklist();
      return true;
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, e.message);
      }
      return false;
    } catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, "更新失败");
      }
      return false;
    } finally {
      isUpdating.value = false;
    }
  }

  Future<void> deleteTrip(int id, BuildContext context) async {
    if (deletingIds.contains(id)) return;
    deletingIds.add(id);
    try {
      JournalToast.showLoading(context, text: "删除中...");
      await _checklistApiClient.deleteTrip(id);
      allTrips.removeWhere((item) => item.id == id);
      await fetchTrips();
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showSuccess(context, "清单已删除");
      }
      _refreshMissionChecklist();
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, e.message);
      }
    } catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, "删除失败");
      }
    } finally {
      deletingIds.remove(id);
    }
  }

  // ==========================================
  // 👇 物品库操作逻辑（适配新 TripItem 模型）
  // ==========================================

  Future<List<ItemLibrary>> fetchAllLibraryItems() async {
    try {
      return await _checklistApiClient.listItems();
    } catch (e) {
      developer.log("获取物品库失败: $e");
    }
    return [];
  }

  // 将选中的物品库商品，同步到行程中（因为新模型没有库ID，我们采用 itemName 进行比对去重）
  Future<void> syncItemsToTrip(Trip trip, List<ItemLibrary> selectedLibItems,
      BuildContext context) async {
    final currentList = trip.itemList ?? [];
    final updatedList = <TripItem>[];

    // 1. 保留原本就在行程里，且这次依然被勾选的物品（为了保留之前的数量 quantity 和 打包状态 isPacked）
    for (var item in currentList) {
      if (selectedLibItems.any((lib) => lib.name == item.itemName)) {
        updatedList.add(item);
      }
    }

    // 2. 找出哪些是全新勾选的，加进行程
    final existingNames = updatedList.map((e) => e.itemName).toSet();
    for (var libItem in selectedLibItems) {
      if (libItem.name != null && !existingNames.contains(libItem.name)) {
        updatedList.add(TripItem(
          id: 0,
          tripId: trip.id,
          itemName: libItem.name!,
          isPacked: false,
          quantity: 1,
        ));
      }
    }

    final saved = await updateTrip(
      trip.copyWith(itemList: updatedList),
      context,
      showToast: false,
    );
    if (saved) Get.back();
  }

  // 更新行程内单个物品的数量，或删除物品
  Future<void> modifyTripItem(Trip trip, TripItem itemToModify, int newQuantity,
      BuildContext context) async {
    if (trip.itemList == null) return;
    final updatedList = trip.itemList!.map((item) => item.copyWith()).toList();

    if (newQuantity <= 0) {
      // 数量为 0 或以下，移除该物品 (通过 itemName 匹配)
      updatedList
          .removeWhere((element) => element.itemName == itemToModify.itemName);
    } else {
      // 修改数量 (由于新模型 quantity 是 final，我们重新创建一个实例替换它)
      int idx = updatedList
          .indexWhere((element) => element.itemName == itemToModify.itemName);
      if (idx != -1) {
        updatedList[idx] = TripItem(
          id: itemToModify.id,
          tripId: itemToModify.tripId,
          itemName: itemToModify.itemName,
          isPacked: itemToModify.isPacked, // 继承原本的打包状态
          quantity: newQuantity,
        );
      }
    }

    final saved = await updateTrip(
      trip.copyWith(itemList: updatedList),
      context,
      showToast: false,
    );
    if (saved) Get.back();
  }

  Future<void> toggleCurrent(int id, BuildContext context) async {
    if (switchingIds.contains(id)) return;
    switchingIds.add(id);
    try {
      JournalToast.showLoading(context, text: "切换中...");
      await _checklistApiClient.switchCurrentTrip(id);
      await fetchTrips();
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showSuccess(context, "当前清单已切换");
      }
      _refreshMissionChecklist();
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) {
        JournalToast.showError(context, e.message);
      }
    } finally {
      switchingIds.remove(id);
    }
  }

  void _refreshMissionChecklist() {
    if (Get.isRegistered<MissionController>()) {
      Get.find<MissionController>().loadItems();
    }
  }
}
