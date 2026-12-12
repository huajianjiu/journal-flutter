import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/core/app_theme_colors.dart';
import 'package:journal/models/trip.dart';
import 'package:journal/models/trip_card_model.dart';
import 'package:journal/models/trip_item.dart';
import 'package:journal/pages/mission_dashboard/widget/trip_edit_dialog.dart';
import 'package:journal/request/request.dart';
import 'package:journal/routers.dart';
import 'package:journal/services/checklist_api_client.dart';
import 'package:journal/services/trip_image_recognition_client.dart';
import 'package:journal/services/voice_service.dart'; // ⚠️ 确保你已经创建了这个文件
import 'package:journal/util/dialog_util.dart';

class MissionController extends GetxController {
  // ========================================================================
  // 1. 核心变量与服务
  // ========================================================================

  // 语音服务
  final VoiceService voiceService = Get.put(VoiceService());
  Timer? _debounceTimer; // 语音防抖定时器

  // 响应式数据
  var tasks = <TripItem>[].obs; // 当前物品列表
  var trips = <TripModel>[].obs; // 行程卡片列表
  var isPackingMode = false.obs; // 是否处于整理模式

  var currentTrip = Rxn<Trip>(); // 当前选中的清单大对象
  var checklistTrips = <Trip>[].obs; // 可切换的清单列表（用于下拉）
  var isParsingTripImage = false.obs;
  int _tripReorderRevision = 0;
  bool _tripReorderSaving = false;
  List<TripModel>? _tripConfirmedOrder;
  final Set<int> _deletingTripIds = <int>{};
  final Set<int> _togglingChecklistItemIds = <int>{};

  // 页面状态
  EasyRefreshController? refreshController = EasyRefreshController();
  var isLoading = true.obs;

  // 遗留变量 (可能后续会优化掉)
  var weatherTemp = "24°".obs;
  var flightStatus = "值机中".obs;
  final ImagePicker _picker = ImagePicker();
  final TripImageRecognitionClient _tripImageRecognitionClient;
  final ChecklistApiClient _checklistApiClient;

  MissionController({
    TripImageRecognitionClient? tripImageRecognitionClient,
    ChecklistApiClient? checklistApiClient,
  })  : _tripImageRecognitionClient =
            tripImageRecognitionClient ?? TripImageRecognitionClient(),
        _checklistApiClient = checklistApiClient ?? ChecklistApiClient();

  // ========================================================================
  // 2. 初始化与生命周期
  // ========================================================================

  @override
  void onInit() {
    super.onInit();
    // 初始化语音服务
    voiceService.init();
    // 加载数据
    loadInitialData();
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    refreshController?.dispose();
    super.onClose();
  }

  // 统一加载入口
  void loadInitialData() {
    tasks.clear();
    loadItems(); // 加载物品
    loadTrips(); // 加载行程卡片
    update(["mission"]);
  }

  // ========================================================================
  // 3. 语音交互逻辑 (新增)
  // ========================================================================

  /// 处理语音识别到的原始文本
  void processVoiceCommand(String text) {
    if (text.isEmpty) return;

    // 防抖处理：避免用户说话停顿导致频繁触发
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();

    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      _executeVoiceCommand(text);
    });
  }

  /// 执行语音指令
  void _executeVoiceCommand(String text) {
    developer.log("正在分析语音指令: $text");

    // 1. 简单的意图判断
    // 如果包含“拿出来”、“取消”等词，视为取消装箱；否则默认为装箱
    bool isNegative =
        text.contains("取消") || text.contains("拿出") || text.contains("没带");
    bool targetStatus = !isNegative;

    // 2. 模糊匹配物品
    List<TripItem> matchedItems = [];

    // 预处理文本：去掉标点符号，只留中文、英文、数字
    String cleanText =
        text.replaceAll(RegExp(r'[^\u4e00-\u9fa5a-zA-Z0-9]'), '');

    for (var item in tasks) {
      // 策略：如果语音文本包含了物品名称，或者物品名称包含了语音里的关键部分
      if (cleanText.contains(item.itemName)) {
        matchedItems.add(item);
      }
    }

    if (matchedItems.isEmpty) {
      if (Get.context != null) {
        // JournalToast.showError(Get.context!, "没听清，或者清单里没有这个物品哦");
      }
      return;
    }

    // 3. 执行操作
    for (var item in matchedItems) {
      // 只有状态不一致时才切换
      if (item.isPacked != targetStatus) {
        toggleChecklistItem(item);
        if (Get.context != null) {
          // JournalToast.show(
          //     Get.context!, "已${targetStatus ? '装箱' : '拿出'}: ${item.itemName}");
        }
      } else {
        // 如果状态已经一样了，提示一下
        // JournalToast.show(Get.context!, "${item.itemName} 已经在那里啦");
      }
    }

    // 清空显示的文字结果
    voiceService.textResult.value = "";
    voiceService.reset();
    update(["mission"]);
  }

  // ========================================================================
  // 4. 物品清单逻辑 (Packing Logic)
  // ========================================================================

  // 获取当前清单详情
  Future<void> loadItems() async {
    try {
      final trip = await _checklistApiClient.currentTrip();
      currentTrip.value = trip;
      tasks.assignAll(trip?.itemList ?? []);
      update(["mission"]);
    } catch (e) {
      currentTrip.value = null;
      tasks.clear();
      update(["mission"]);
      developer.log("获取当前清单失败: $e");
    }
  }

  // 切换物品装箱状态 (支持乐观更新)
  Future<void> toggleChecklistItem(TripItem item) async {
    if (item.id <= 0 || !_togglingChecklistItemIds.add(item.id)) return;
    HapticFeedback.lightImpact();

    // 乐观更新 UI：先变状态，再请求接口
    final originalState = item.isPacked;
    item.isPacked = !originalState;
    tasks.refresh(); // 刷新箱子区域 (SuitcaseView 监听了 tasks)
    currentTrip.refresh(); // 刷新未装箱区域 (UnpackGridView 监听了 currentTrip)
    update(["mission"]);

    try {
      final updated =
          await _checklistApiClient.toggleTripItem(item.id, item.isPacked);
      item.isPacked = updated.isPacked;
      final trip = currentTrip.value;
      if (trip != null && trip.itemList != null) {
        final index = trip.itemList!.indexWhere((e) => e.id == updated.id);
        if (index != -1) {
          trip.itemList![index] = updated;
        }
      }
      final taskIndex = tasks.indexWhere((e) => e.id == updated.id);
      if (taskIndex != -1) {
        tasks[taskIndex] = updated;
      }
      tasks.refresh();
      currentTrip.refresh();
      update(["mission"]);
    } catch (e) {
      // 失败回滚
      item.isPacked = originalState;
      tasks.refresh(); // 刷新箱子区域 (SuitcaseView 监听了 tasks)
      currentTrip.refresh(); // 刷新未装箱区域 (UnpackGridView 监听了 currentTrip)
      update(["mission"]);
      if (Get.context != null) {
        JournalToast.showError(Get.context!, "状态同步失败，请重试");
      }
    } finally {
      _togglingChecklistItemIds.remove(item.id);
    }
  }

  // 切换清单行程 (预留功能)
  Future<void> switchTripDetail(int tripId) async {
    isLoading.value = true;
    update(["mission"]);
    try {
      currentTrip.value = await _checklistApiClient.tripDetail(tripId);
      tasks.assignAll(currentTrip.value?.itemList ?? []);
    } catch (e) {
      currentTrip.value = null;
      tasks.clear();
      developer.log("切换清单失败: $e");
    } finally {
      isLoading.value = false;
      update(["mission"]);
    }
  }

  void reorderTasks(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final item = tasks.removeAt(oldIndex);
    tasks.insert(newIndex, item);
  }

  void toggleAllTasks() {
    for (var element in tasks) {
      element.isPacked = false;
    }
    update(["mission"]);
  }

  // ========================================================================
  // 5. 行程卡片逻辑 (Trip Card Logic)
  // ========================================================================

  Future<void> loadTrips() async {
    try {
      final response = await HttpRequest.request(Method.get, "/travel/list");
      if (!_isSuccessResponse(response)) {
        throw Exception(_responseMessage(response, "加载行程失败"));
      }
      final data = response['data'];
      final loaded = <TripModel>[];
      if (data is List) {
        for (final element in data) {
          if (element is Map) {
            loaded.add(TripModel.fromJson(Map<String, dynamic>.from(element)));
          }
        }
      }
      trips.assignAll(loaded);
      update(["mission"]);
    } catch (e) {
      print("加载行程失败: $e");
    }
  }

  // 拖拽排序行程
  void reorderTrips(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= trips.length ||
        newIndex < 0 ||
        newIndex > trips.length ||
        _deletingTripIds.isNotEmpty) {
      return;
    }
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    if (oldIndex == newIndex) return;
    if (newIndex < 0 || newIndex >= trips.length) return;

    _tripConfirmedOrder ??= List<TripModel>.from(trips);
    final ordered = List<TripModel>.from(trips);
    final item = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, item);
    _resetTripIndexes(ordered);
    trips.assignAll(ordered);
    update(["mission"]);

    _tripReorderRevision++;
    unawaited(_persistLatestTripOrder());
  }

  // 删除行程
  void deleteTrip(TripModel trip, BuildContext context) {
    if (trip.id != null && _deletingTripIds.contains(trip.id)) {
      JournalToast.show(context, "正在删除该行程，请稍候");
      return;
    }
    JournalDialog.show(
      context,
      title: "确认删除",
      content: "确定要删除 ${trip.depCity}-${trip.arrCity} 的行程吗？",
      confirmText: "删除",
      onConfirm: () {
        unawaited(_deleteTrip(trip, context));
      },
    );
  }

  // 显示编辑/新增确认框
  void showConfirmDialog(TripModel trip, BuildContext context,
      {TripModel? existingTrip}) {
    if (trip.id != null && _deletingTripIds.contains(trip.id)) {
      JournalToast.show(context, "正在删除该行程，请稍候");
      return;
    }
    if (_tripReorderSaving) {
      JournalToast.show(context, "正在保存行程顺序，请稍候");
      return;
    }
    Get.bottomSheet(
      TripEditDialog(
        initialTrip: trip,
        onConfirm: (newTrip) => existingTrip == null
            ? _createTrip(newTrip, context)
            : _updateTrip(existingTrip, newTrip, context),
      ),
      isScrollControlled: true,
      enableDrag: true,
    );
  }

  Future<String?> _createTrip(TripModel newTrip, BuildContext context) async {
    try {
      final response = await HttpRequest.request(
        Method.post,
        "/travel/save",
        params: newTrip.toJson(),
      );
      final saved = _tripFromResponse(response);
      if (saved == null ||
          saved.id == null ||
          saved.id! <= 0 ||
          saved.indexOrder == null ||
          saved.indexOrder! < 0) {
        return "服务端返回的行程数据不完整，请刷新后重试";
      }
      trips.add(saved);
      update(["mission"]);
      if (context.mounted) {
        JournalToast.showSuccess(context, "行程已添加");
      }
      return null;
    } catch (e) {
      developer.log("新增行程失败: $e");
      return "保存失败，请稍后重试";
    }
  }

  Future<String?> _updateTrip(
    TripModel existingTrip,
    TripModel newTrip,
    BuildContext context,
  ) async {
    if (existingTrip.id == null) {
      return "行程尚未保存，请先刷新列表";
    }
    final index = trips.indexOf(existingTrip);
    if (index == -1) {
      return "行程已不存在，请刷新后重试";
    }

    newTrip.id = existingTrip.id;
    newTrip.indexOrder = existingTrip.indexOrder;
    trips[index] = newTrip;
    update(["mission"]);

    try {
      final response = await HttpRequest.request(
        Method.put,
        "/travel/edit",
        params: newTrip.toJson(),
      );
      final updated = _tripFromResponse(response);
      if (updated == null ||
          updated.id != existingTrip.id ||
          updated.indexOrder == null ||
          updated.indexOrder! < 0) {
        throw Exception(_responseMessage(response, "更新行程失败"));
      }
      trips[index] = updated;
      update(["mission"]);
      if (context.mounted) {
        JournalToast.showSuccess(context, "行程已更新");
      }
      return null;
    } catch (e) {
      developer.log("更新行程失败: $e");
      trips[index] = existingTrip;
      update(["mission"]);
      return "更新失败，已恢复原内容，请稍后重试";
    }
  }

  Future<void> _deleteTrip(TripModel trip, BuildContext context) async {
    final tripId = trip.id;
    if (tripId == null) {
      if (context.mounted) {
        JournalToast.showError(context, "行程尚未保存，无法删除");
      }
      return;
    }
    if (_tripReorderSaving) {
      if (context.mounted) {
        JournalToast.show(context, "正在保存行程顺序，请稍后再删除");
      }
      return;
    }
    if (!_deletingTripIds.add(tripId)) return;

    try {
      final response = await HttpRequest.request(
        Method.delete,
        "/travel/delete/$tripId",
      );
      if (!_isSuccessResponse(response)) {
        throw Exception(_responseMessage(response, "删除行程失败"));
      }
      final index = trips.indexWhere((item) => item.id == tripId);
      if (index != -1) {
        trips.removeAt(index);
        _resetTripIndexes(trips);
        update(["mission"]);
      }
      if (context.mounted) {
        JournalToast.showSuccess(context, "行程已删除");
      }
    } catch (e) {
      developer.log("删除行程失败: $e");
      if (context.mounted) {
        JournalToast.showError(context, "删除失败，行程未修改，请稍后重试");
      }
    } finally {
      _deletingTripIds.remove(tripId);
    }
  }

  Future<void> _persistLatestTripOrder() async {
    if (_tripReorderSaving) return;
    _tripReorderSaving = true;
    try {
      while (true) {
        final revision = _tripReorderRevision;
        final requestedOrder = List<TripModel>.from(trips);
        final response = await HttpRequest.request(
          Method.post,
          "/travel/reorder",
          params: requestedOrder.map((trip) => trip.toJson()).toList(),
        );
        if (!_isSuccessResponse(response)) {
          throw Exception(_responseMessage(response, "保存行程顺序失败"));
        }

        _tripConfirmedOrder = requestedOrder;
        if (revision == _tripReorderRevision) {
          _tripConfirmedOrder = null;
          break;
        }
      }
    } catch (e) {
      developer.log("保存行程顺序失败: $e");
      final rollbackOrder = _tripConfirmedOrder;
      if (rollbackOrder != null) {
        trips.assignAll(rollbackOrder);
        _resetTripIndexes(trips);
        update(["mission"]);
      }
      _tripConfirmedOrder = null;
      _tripReorderRevision++;
      final context = Get.context;
      if (context != null && context.mounted) {
        JournalToast.showError(context, "排序保存失败，已恢复到服务端确认的顺序");
      }
    } finally {
      _tripReorderSaving = false;
    }
  }

  void _resetTripIndexes(List<TripModel> items) {
    for (var index = 0; index < items.length; index++) {
      items[index].indexOrder = index;
    }
  }

  bool _isSuccessResponse(dynamic response) {
    return response is Map && response['code'] == 0;
  }

  TripModel? _tripFromResponse(dynamic response) {
    if (!_isSuccessResponse(response)) return null;
    final data = response['data'];
    if (data is! Map) return null;
    return TripModel.fromJson(Map<String, dynamic>.from(data));
  }

  String _responseMessage(dynamic response, String fallback) {
    if (response is Map) {
      final message = response['msg'] ?? response['errorMsg'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }
    return fallback;
  }

  // ========================================================================
  // 6. 弹窗与上传逻辑 (UI Helpers)
  // ========================================================================

  // 显示添加行程的底部弹窗
  void showUploadDialog(BuildContext context) {
    if (isParsingTripImage.value) {
      JournalToast.show(context, "正在识别行程图片，请稍候");
      return;
    }
    var appColors = Theme.of(context).extension<AppThemeColors>()!;

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: appColors.cardBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "添加行程",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: appColors.primaryText,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: appColors.secondaryText),
                  onPressed: () => Get.back(),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildUploadOption(
              context,
              icon: Icons.photo_library_outlined,
              label: "从相册选择",
              desc: "识别截图或照片",
              enabled: !isParsingTripImage.value,
              onTap: () {
                Get.back();
                _pickImage(ImageSource.gallery, context);
              },
            ),
            const SizedBox(height: 16),
            _buildUploadOption(
              context,
              icon: Icons.camera_alt_outlined,
              label: "拍照识别",
              desc: "拍摄车票或行程单",
              enabled: !isParsingTripImage.value,
              onTap: () {
                Get.back();
                _pickImage(ImageSource.camera, context);
              },
            ),
            const SizedBox(height: 16),
            _buildUploadOption(
              context,
              icon: Icons.edit_note_outlined,
              label: "手动添加",
              desc: "手动输入行程信息",
              enabled: !isParsingTripImage.value,
              onTap: () {
                Get.back();
                _showManualAddDialog(context);
              },
            ),
            const SizedBox(height: 12),
            Text(
              "图片仅用于本次行程识别，不会保存到相册或对象存储。",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: appColors.secondaryText,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  // 构建选项 Cell
  Widget _buildUploadOption(BuildContext context,
      {required IconData icon,
      required String label,
      required String desc,
      bool enabled = true,
      required VoidCallback onTap}) {
    var appColors = Theme.of(context).extension<AppThemeColors>()!;

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: appColors.backgroundColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: appColors.secondaryText.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: appColors.primaryText.withOpacity(0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: appColors.primaryText, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: appColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: TextStyle(
                        fontSize: 12,
                        color: appColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: appColors.secondaryText),
            ],
          ),
        ),
      ),
    );
  }

  // 手动添加弹窗
  void _showManualAddDialog(BuildContext context) {
    final emptyTrip = TripModel.fromJson({
      'type': 'Train',
      'status': 'Pending',
      'transport': {'number': '', 'duration': ''},
      'departure': {
        'city': '',
        'station_airport': '',
        'time': '00:00',
        'date': DateTime.now().toString().substring(0, 10),
        'gate_platform': ''
      },
      'arrival': {
        'city': '',
        'station_airport': '',
        'time': '00:00',
        'day_diff': 0
      },
      'finance': {'seat_class': '', 'seat_detail': ''},
      'meta': {'remark': ''}
    });

    showConfirmDialog(emptyTrip, context);
  }

  // 选图并上传 OCR
  Future<void> _pickImage(ImageSource source, BuildContext context) async {
    if (isParsingTripImage.value) {
      if (context.mounted) {
        JournalToast.show(context, "正在识别行程图片，请稍候");
      }
      return;
    }
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (image != null) {
        if (context.mounted) {
          await _uploadAndParseImage(File(image.path), context);
        }
      }
    } catch (e) {
      if (context.mounted) JournalToast.showError(context, '选择图片失败: $e');
    }
  }

  // 上传图片进行 AI 解析
  Future<void> _uploadAndParseImage(
      File imageFile, BuildContext context) async {
    if (isParsingTripImage.value) return;
    isParsingTripImage.value = true;
    update(["mission"]);
    bool loadingVisible = false;

    try {
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );
      loadingVisible = true;

      final trip = await _tripImageRecognitionClient.recognize(imageFile);
      if (loadingVisible) {
        Get.back();
        loadingVisible = false;
      }
      if (context.mounted) {
        showConfirmDialog(trip, context);
      }
    } on TripImageRecognitionException catch (e) {
      if (loadingVisible) {
        Get.back();
        loadingVisible = false;
      }
      developer.log("行程图片识别失败: type=${e.type.name}");
      if (context.mounted) {
        JournalToast.showError(context, e.message);
      }
    } catch (e) {
      if (loadingVisible) {
        Get.back();
        loadingVisible = false;
      }
      developer.log("行程图片识别异常: $e");
      if (context.mounted) {
        JournalToast.showError(context, "图片识别失败，请稍后重试");
      }
    } finally {
      if (loadingVisible) {
        Get.back();
      }
      isParsingTripImage.value = false;
      update(["mission"]);
    }
  }

  // 跳转
  nav2ToTripList(BuildContext context) {
    Get.toNamed(Routers.TripChecklistPageUrl);
  }
}
