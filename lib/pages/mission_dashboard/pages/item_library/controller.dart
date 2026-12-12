import 'dart:io';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/core/log.dart';
import 'package:journal/models/item_library_model.dart';
import 'package:journal/services/checklist_api_client.dart';
import 'package:journal/util/qiniu_storage.dart';
import 'package:journal/util/media_util.dart';

class ItemLibraryController extends GetxController {
  final ChecklistApiClient _checklistApiClient;

  ItemLibraryController({ChecklistApiClient? checklistApiClient})
      : _checklistApiClient = checklistApiClient ?? ChecklistApiClient();

  final RxString searchQuery = "".obs;
  final TextEditingController searchController = TextEditingController();
  // 4. 新增：清空搜索框逻辑
  void clearSearch() {
    searchController.clear();
    searchQuery.value = "";
  }

  // 状态：所有物品列表
  final RxList<ItemLibrary> allItems = <ItemLibrary>[].obs;

  // 状态：当前选中的分类，默认“全部”
  final RxString selectedCategory = "全部".obs;

  // 状态：加载中
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;

  // 预设分类（参考截图 IMG_2994）
  final RxList<String> categories = ["衣物", "数码产品", "洗漱", "证件", "医药", "其它"].obs;

  @override
  void onInit() {
    super.onInit();
    fetchItems();
  }

  Future<void> fetchItems() async {
    isLoading.value = true;
    try {
      final list = await _checklistApiClient.listItems();
      allItems.assignAll(list);
      _mergeCategories(list);
      update(["item_library"]);
    } on ChecklistApiException catch (e) {
      Log().d("获取物品库失败: ${e.message}");
    } catch (e) {
      Log().d("获取物品库异常: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // 计算属性：根据选中的分类过滤列表
// 2. 修改：displayItems 逻辑（支持分类 + 搜索双重过滤）
  List<ItemLibrary> get displayItems {
    var list = allItems.toList();

    // A. 先根据分类过滤
    if (selectedCategory.value != "全部") {
      list = list
          .where((item) => item.category == selectedCategory.value)
          .toList();
    }

    // B. 再根据搜索词过滤 (忽略大小写)
    if (searchQuery.value.isNotEmpty) {
      list = list
          .where((item) => (item.name ?? "")
              .toLowerCase()
              .contains(searchQuery.value.toLowerCase()))
          .toList();
    }

    return list;
  }

  // 获取某分类下的数量
// 3. 修改：获取某分类下的数量（让数量也跟随搜索词动态变化）
  int getCountByCategory(String cat) {
    var list = allItems.toList();
    // 如果有搜索词，先算出符合搜索词的总池子
    if (searchQuery.value.isNotEmpty) {
      list = list
          .where((item) => (item.name ?? "")
              .toLowerCase()
              .contains(searchQuery.value.toLowerCase()))
          .toList();
    }

    if (cat == "全部") return list.length;
    return list.where((item) => item.category == cat).length;
  }

  // 新增物品
  Future<bool> addItem(
      String name, String category, String? img, BuildContext? context) async {
    final normalizedName = name.trim();
    final normalizedCategory = category.trim();
    if (normalizedName.isEmpty) {
      _showError(context, "请输入物品名称");
      return false;
    }
    if (isSubmitting.value) return false;
    isSubmitting.value = true;

    try {
      if (context != null && context.mounted) {
        JournalToast.showLoading(context, text: "添加中...");
      }
      final created = await _checklistApiClient.addItem(
        name: normalizedName,
        category: normalizedCategory.isEmpty ? "其它" : normalizedCategory,
        img: img,
      );
      allItems.add(created);
      _mergeCategories(allItems);
      update(["item_library"]);
      if (context != null && context.mounted) {
        JournalToast.dismiss();
        JournalToast.showSuccess(context, "已添加 $normalizedName");
      }
      return true;
    } on ChecklistApiException catch (e) {
      if (context != null && context.mounted) {
        _showError(context, e.message);
      }
      return false;
    } catch (e) {
      if (context != null && context.mounted) {
        _showError(context, "添加失败，请稍后重试");
      }
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  // --- 新增：弹窗中暂存的图片 URL ---
  final RxnString tempImgUrl = RxnString(null);

  EasyRefreshController easyRefreshController = EasyRefreshController();

  // --- 新增：图片选择与上传逻辑 (基于你提供的示例) ---
  Future<void> pickAndUploadImage(BuildContext context) async {
    try {
      // 1. 选择图片
      File? file = await MediaHelper.pickImageWithPermission(context);
      if (file == null) return;

      String userId = "item_library"; // 或者是当前用户的真实ID

      if (context.mounted) {
        // 2. 上传到腾讯云 COS
        String? url = await QiniuStorageService().uploadFile(
            filePath: file.path,
            userId: userId,
            prefix: "item_img", // 修改前缀为物品图片
            context: context // 自动展示 loading
            );

        if (url == null) return; // 内部已处理 Toast

        // 3. 更新暂存的 URL，UI 会自动刷新显示图片
        tempImgUrl.value = url;
      }
    } catch (e) {
      Log().d("上传失败: $e");
      if (context.mounted) {
        JournalToast.showError(context, "上传失败");
      }
    } finally {
      JournalToast.dismiss();
    }
  }

  // 删除物品
  Future<bool> deleteItem(int id, BuildContext? context) async {
    if (isSubmitting.value) return false;
    isSubmitting.value = true;
    try {
      if (context != null && context.mounted) {
        JournalToast.showLoading(context, text: "删除中...");
      }
      await _checklistApiClient.deleteItem(id);
      allItems.removeWhere((item) => item.id == id);
      update(["item_library"]);
      if (context != null && context.mounted) {
        JournalToast.dismiss();
        JournalToast.showSuccess(context, "物品已删除");
      }
      return true;
    } on ChecklistApiException catch (e) {
      if (context != null && context.mounted) {
        _showError(context, e.message);
      }
      return false;
    } catch (e) {
      if (context != null && context.mounted) {
        _showError(context, "删除失败，请稍后重试");
      }
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  RxBool showTip = true.obs;

  ScrollController? scrollController = ScrollController();
  void dismissTip() {
    showTip.value = false;
    update(["item_library"]);
  }

  // 更新物品
  Future<bool> updateItem(ItemLibrary item, BuildContext? context) async {
    if (item.id == null || item.id! <= 0) {
      _showError(context, "物品尚未保存，无法更新");
      return false;
    }
    final normalizedName = item.name?.trim() ?? "";
    if (normalizedName.isEmpty) {
      _showError(context, "请输入物品名称");
      return false;
    }
    if (isSubmitting.value) return false;
    isSubmitting.value = true;

    try {
      if (context != null && context.mounted) {
        JournalToast.showLoading(context, text: "更新中...");
      }
      final request = ItemLibrary(
        id: item.id,
        name: normalizedName,
        category:
            (item.category ?? "").trim().isEmpty ? "其它" : item.category!.trim(),
        icon: item.icon,
        img: item.img,
        createTime: item.createTime,
      );
      final updated = await _checklistApiClient.updateItem(request);
      final index = allItems.indexWhere((e) => e.id == updated.id);
      if (index != -1) {
        allItems[index] = updated;
      } else {
        allItems.add(updated);
      }
      _mergeCategories(allItems);
      update(["item_library"]);
      if (context != null && context.mounted) {
        JournalToast.dismiss();
        Get.back();
        JournalToast.showSuccess(context, "更新成功");
      }
      return true;
    } on ChecklistApiException catch (e) {
      if (context != null && context.mounted) {
        _showError(context, e.message);
      }
      return false;
    } catch (e) {
      Log().d("更新物品异常:  $e");
      if (context != null && context.mounted) {
        _showError(context, "更新失败，请稍后重试");
      }
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  void _mergeCategories(List<ItemLibrary> items) {
    final merged = <String>{
      "衣物",
      "数码产品",
      "洗漱",
      "证件",
      "医药",
      "其它",
    };
    for (final item in items) {
      if (item.category != null && item.category!.isNotEmpty) {
        merged.add(item.category!);
      }
    }
    categories.assignAll(merged.toList());
  }

  void _showError(BuildContext? context, String message) {
    if (context != null && context.mounted) {
      JournalToast.dismiss();
      JournalToast.showError(context, message);
    }
  }
}
