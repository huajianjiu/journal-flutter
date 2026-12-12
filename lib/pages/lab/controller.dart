import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/models/expense.dart';
import 'package:journal/pages/lab/sankey/view.dart';
import 'package:journal/request/request.dart';
import 'package:journal/util/sp_util.dart';
import 'package:journal/util/toast_util.dart';

class LabController extends GetxController {
  bool _loadingSankey = false;

  void resetGuide() {
    SpUtil.clearAllGuides();
    ToastUtil.showSnackBar("重置成功", "请重新打开APP");
  }

  Future<void> nav2SankeyChart(BuildContext context) async {
    if (_loadingSankey) return;
    _loadingSankey = true;
    var loadingVisible = false;
    try {
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );
      loadingVisible = true;
      final expenses = await ExpenseService().getAllExpenses();
      if (loadingVisible) {
        Get.back();
        loadingVisible = false;
      }
      Get.to(SankeyChartView(expenses: expenses));
    } catch (e) {
      if (loadingVisible) Get.back();
      if (context.mounted) {
        JournalToast.showError(context, "账单加载失败，请重试");
      }
    } finally {
      _loadingSankey = false;
    }
  }
}

class ExpenseService {
  final Future<dynamic> Function(Method method, String path)? request;

  ExpenseService({this.request});

  Future<List<Expense>> getAllExpenses() async {
    final response = request == null
        ? await HttpRequest.request<dynamic>(Method.get, "/expense/all")
        : await request!(Method.get, "/expense/all");
    if (response is! Map || response['code'] != 0) {
      throw StateError(
        response is Map
            ? (response['msg'] ?? response['errorMsg'] ?? '账单加载失败').toString()
            : '网络请求失败',
      );
    }
    final data = response['data'];
    if (data == null) return [];
    if (data is! List) throw const FormatException('全部账单格式错误');
    return data
        .whereType<Map>()
        .map((item) => Expense.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}
