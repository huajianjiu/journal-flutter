import 'dart:developer' as developer;

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/models/checklist_template_model.dart';
import 'package:journal/models/item_library_model.dart';
import 'package:journal/pages/mission_dashboard/controller.dart';
import 'package:journal/services/checklist_api_client.dart';

class TemplateListController extends GetxController {
  final ChecklistApiClient _checklistApiClient;

  TemplateListController({ChecklistApiClient? checklistApiClient})
      : _checklistApiClient = checklistApiClient ?? ChecklistApiClient();

  final RxString searchQuery = "".obs;
  final TextEditingController searchController = TextEditingController();
  final RxList<ChecklistTemplate> allTemplates = <ChecklistTemplate>[].obs;
  final RxString selectedCategory = "全部".obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxSet<int> deletingIds = <int>{}.obs;
  final RxList<String> categories = ["旅行", "出差", "户外", "日常", "其它"].obs;

  EasyRefreshController easyRefreshController = EasyRefreshController();
  ScrollController scrollController = ScrollController();

  @override
  void onInit() {
    super.onInit();
    fetchTemplates();
  }

  void clearSearch() {
    searchController.clear();
    searchQuery.value = "";
  }

  Future<void> fetchTemplates() async {
    isLoading.value = true;
    try {
      final templates = await _checklistApiClient.listTemplates();
      allTemplates.assignAll(templates);
      _mergeCategories(templates);
      update(["template_list"]);
    } on ChecklistApiException catch (e) {
      developer.log("获取模版失败: ${e.message}");
    } catch (e) {
      developer.log("获取模版异常: $e");
    } finally {
      isLoading.value = false;
    }
  }

  List<ChecklistTemplate> get displayTemplates {
    var list = allTemplates.toList();
    if (selectedCategory.value != "全部") {
      list = list
          .where((item) => item.category == selectedCategory.value)
          .toList();
    }
    if (searchQuery.value.isNotEmpty) {
      list = list
          .where((item) => (item.name ?? "")
              .toLowerCase()
              .contains(searchQuery.value.toLowerCase()))
          .toList();
    }
    return list;
  }

  Future<bool> addTemplate(String name, String description, String category,
      BuildContext context) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      JournalToast.showError(context, "请输入模版名称");
      return false;
    }
    if (isSubmitting.value) return false;
    isSubmitting.value = true;
    try {
      JournalToast.showLoading(context, text: "创建中...");
      final created = await _checklistApiClient.createTemplate(
        ChecklistTemplate(
          name: normalizedName,
          description: description.trim(),
          category: category.trim().isEmpty ? "其它" : category.trim(),
          itemList: [],
        ),
      );
      allTemplates.add(created);
      _mergeCategories(allTemplates);
      update(["template_list"]);
      JournalToast.dismiss();
      if (context.mounted) {
        Get.back();
        JournalToast.showSuccess(context, "模版已创建");
      }
      return true;
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) JournalToast.showError(context, e.message);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> updateTemplate(ChecklistTemplate template, BuildContext? context,
      {bool showToast = true}) async {
    if (isSubmitting.value || template.id == null) return false;
    isSubmitting.value = true;
    try {
      if (showToast && context != null && context.mounted) {
        JournalToast.showLoading(context, text: "保存中...");
      }
      final updated = await _checklistApiClient.updateTemplate(template);
      final index = allTemplates.indexWhere((e) => e.id == updated.id);
      if (index != -1) {
        allTemplates[index] = updated;
      } else {
        allTemplates.add(updated);
      }
      _mergeCategories(allTemplates);
      update(["template_list"]);
      JournalToast.dismiss();
      if (showToast && context != null && context.mounted) {
        JournalToast.showSuccess(context, "模版已更新");
      }
      return true;
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context != null && context.mounted) {
        JournalToast.showError(context, e.message);
      }
      return false;
    } catch (e) {
      JournalToast.dismiss();
      if (context != null && context.mounted) {
        JournalToast.showError(context, "更新失败，请稍后重试");
      }
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> deleteTemplate(int id, BuildContext context) async {
    if (deletingIds.contains(id)) return false;
    deletingIds.add(id);
    try {
      JournalToast.showLoading(context, text: "删除中...");
      await _checklistApiClient.deleteTemplate(id);
      allTemplates.removeWhere((item) => item.id == id);
      JournalToast.dismiss();
      if (context.mounted) JournalToast.showSuccess(context, "模版已删除");
      return true;
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) JournalToast.showError(context, e.message);
      return false;
    } finally {
      deletingIds.remove(id);
    }
  }

  Future<bool> copyTemplate(
      int id, String newName, BuildContext context) async {
    if (isSubmitting.value) return false;
    final normalizedName = newName.trim();
    if (normalizedName.isEmpty) {
      JournalToast.showError(context, "请输入副本名称");
      return false;
    }
    isSubmitting.value = true;
    try {
      JournalToast.showLoading(context, text: "复制中...");
      final created =
          await _checklistApiClient.copyTemplate(id, normalizedName);
      allTemplates.add(created);
      _mergeCategories(allTemplates);
      JournalToast.dismiss();
      if (context.mounted) JournalToast.showSuccess(context, "副本已创建");
      return true;
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) JournalToast.showError(context, e.message);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<List<ItemLibrary>> fetchAllLibraryItems() async {
    try {
      return await _checklistApiClient.listItems();
    } on ChecklistApiException catch (e) {
      developer.log("获取物品库失败: ${e.message}");
      return [];
    }
  }

  Future<bool> syncItemsToTemplate(ChecklistTemplate template,
      List<ItemLibrary> selectedItems, BuildContext? context) async {
    final selectedIds = selectedItems
        .where((item) => item.id != null)
        .map((item) => item.id!)
        .toSet();
    final updatedItems = <TemplateItem>[];

    for (final item in template.itemList ?? []) {
      if (item.itemId != null && selectedIds.contains(item.itemId)) {
        updatedItems.add(item.deepCopy(templateId: template.id));
      }
    }

    for (final libraryItem in selectedItems) {
      if (libraryItem.id == null) continue;
      final alreadyPresent =
          updatedItems.any((item) => item.itemId == libraryItem.id);
      if (!alreadyPresent) {
        updatedItems.add(TemplateItem(
          id: 0,
          templateId: template.id,
          itemId: libraryItem.id,
          quantity: 1,
          category: libraryItem.category,
          itemName: libraryItem.name ?? "未知物品",
          img: libraryItem.img,
        ));
      }
    }

    final saved = await updateTemplate(
      template.deepCopy(id: template.id)..itemList = updatedItems,
      context,
      showToast: false,
    );
    if (saved && context != null && context.mounted) Get.back();
    return saved;
  }

  Future<bool> modifyTemplateItem(ChecklistTemplate template,
      TemplateItem itemToModify, int newQuantity, BuildContext? context) async {
    if (template.itemList == null) return false;
    final copiedItems =
        template.itemList!.map((item) => item.deepCopy()).toList();
    final index = copiedItems.indexWhere((item) =>
        item.id == itemToModify.id &&
        item.itemId == itemToModify.itemId &&
        item.itemName == itemToModify.itemName);
    if (index == -1) return false;

    if (newQuantity <= 0) {
      copiedItems.removeAt(index);
    } else {
      copiedItems[index].quantity = newQuantity;
    }
    final saved = await updateTemplate(
      template.deepCopy(id: template.id)..itemList = copiedItems,
      context,
      showToast: false,
    );
    if (saved && context != null && context.mounted) Get.back();
    return saved;
  }

  Future<bool> instantiateTemplate(
      int templateId, String name, BuildContext context) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      JournalToast.showError(context, "请输入清单名称");
      return false;
    }
    if (isSubmitting.value) return false;
    isSubmitting.value = true;
    try {
      JournalToast.showLoading(context, text: "创建清单中...");
      await _checklistApiClient.instantiateTemplate(templateId, normalizedName);
      JournalToast.dismiss();
      if (context.mounted) {
        Get.back();
        JournalToast.showSuccess(context, "清单已创建");
      }
      if (Get.isRegistered<MissionController>()) {
        Get.find<MissionController>().loadInitialData();
      }
      return true;
    } on ChecklistApiException catch (e) {
      JournalToast.dismiss();
      if (context.mounted) JournalToast.showError(context, e.message);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  void _mergeCategories(List<ChecklistTemplate> templates) {
    final merged = <String>{"旅行", "出差", "户外", "日常", "其它"};
    for (final template in templates) {
      if (template.category != null && template.category!.isNotEmpty) {
        merged.add(template.category!);
      }
    }
    categories.assignAll(merged.toList());
  }
}
