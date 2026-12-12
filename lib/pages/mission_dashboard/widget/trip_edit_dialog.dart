import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:journal/core/app_theme_colors.dart';
import 'package:journal/models/trip_card_model.dart';

class TripEditDialog extends StatefulWidget {
  final TripModel initialTrip;
  final Future<String?> Function(TripModel) onConfirm;

  const TripEditDialog({
    Key? key,
    required this.initialTrip,
    required this.onConfirm,
  }) : super(key: key);

  @override
  State<TripEditDialog> createState() => _TripEditDialogState();
}

class _TripEditDialogState extends State<TripEditDialog> {
  late TextEditingController _numberController;
  late TextEditingController _depCityController;
  late TextEditingController _arrCityController;
  late TextEditingController _depStationController;
  late TextEditingController _arrStationController;
  late TextEditingController _depDateController;
  late TextEditingController _depTimeController;
  late TextEditingController _arrTimeController;
  late TextEditingController _seatClassController;
  late TextEditingController _seatDetailController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _numberController = TextEditingController(text: widget.initialTrip.number);
    _depCityController =
        TextEditingController(text: widget.initialTrip.depCity);
    _arrCityController =
        TextEditingController(text: widget.initialTrip.arrCity);
    _depStationController =
        TextEditingController(text: widget.initialTrip.depStation ?? "");
    _arrStationController =
        TextEditingController(text: widget.initialTrip.arrStation ?? "");
    _depDateController =
        TextEditingController(text: widget.initialTrip.depDate);
    _depTimeController =
        TextEditingController(text: widget.initialTrip.depTime);
    _arrTimeController =
        TextEditingController(text: widget.initialTrip.arrTime);
    _seatClassController =
        TextEditingController(text: widget.initialTrip.seatClass ?? "");
    _seatDetailController =
        TextEditingController(text: widget.initialTrip.seatDetail ?? "");
  }

  @override
  void dispose() {
    _numberController.dispose();
    _depCityController.dispose();
    _arrCityController.dispose();
    _depStationController.dispose();
    _arrStationController.dispose();
    _depDateController.dispose();
    _depTimeController.dispose();
    _arrTimeController.dispose();
    _seatClassController.dispose();
    _seatDetailController.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    if (_saving) return;
    final validationError = _validateInputs();
    if (validationError != null) {
      Get.snackbar("无法保存", validationError);
      return;
    }

    // 构造 JSON 数据以创建新的 TripModel
    Map<String, dynamic> json = {
      'type': widget.initialTrip.type,
      'status': widget.initialTrip.status,
      'transport': {
        'number': _numberController.text.trim(),
        'duration': widget.initialTrip.duration, // 暂时保留原时长
      },
      'departure': {
        'city': _depCityController.text.trim(),
        'station_airport': _depStationController.text.trim(),
        'time': _depTimeController.text.trim(),
        'date': _depDateController.text.trim(),
        'gate_platform': widget.initialTrip.depGate,
      },
      'arrival': {
        'city': _arrCityController.text.trim(),
        'station_airport': _arrStationController.text.trim(),
        'time': _arrTimeController.text.trim(),
        'day_diff': widget.initialTrip.dayDiff,
      },
      'finance': {
        'seat_class': _seatClassController.text.trim(),
        'seat_detail': _seatDetailController.text.trim(),
      },
      'meta': {
        'remark': widget.initialTrip.remark,
      }
    };

    setState(() => _saving = true);
    try {
      final newTrip = TripModel.fromJson(json);
      final error = await widget.onConfirm(newTrip);
      if (!mounted) return;
      if (error == null) {
        Get.back();
      } else {
        setState(() => _saving = false);
        Get.snackbar("保存失败", error);
      }
    } catch (e) {
      print("Error saving trip: $e");
      if (!mounted) return;
      setState(() => _saving = false);
      Get.snackbar("保存失败", "请检查网络后重试");
    }
  }

  String? _validateInputs() {
    if (_numberController.text.trim().isEmpty) {
      return "请填写车次或航班号";
    }
    if (_depCityController.text.trim().isEmpty) {
      return "请填写出发城市";
    }
    if (_arrCityController.text.trim().isEmpty) {
      return "请填写到达城市";
    }

    final depDate = _depDateController.text.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(depDate)) {
      return "出发日期格式应为 YYYY-MM-DD";
    }
    try {
      final parts = depDate.split('-').map(int.parse).toList();
      final parsed = DateTime(parts[0], parts[1], parts[2]);
      if (parsed.year != parts[0] ||
          parsed.month != parts[1] ||
          parsed.day != parts[2]) {
        return "请填写有效的出发日期";
      }
    } catch (_) {
      return "请填写有效的出发日期";
    }

    if (!_isValidTime(_depTimeController.text.trim())) {
      return "出发时间格式应为 HH:mm";
    }
    if (!_isValidTime(_arrTimeController.text.trim())) {
      return "到达时间格式应为 HH:mm";
    }
    return null;
  }

  bool _isValidTime(String value) {
    return RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value);
  }

  @override
  Widget build(BuildContext context) {
    var appColors = Theme.of(context).extension<AppThemeColors>()!;
    // 键盘弹出时，避免遮挡
    return Container(
      height: MediaQuery.of(context).size.height * 0.85, // 占屏幕 85% 高度
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      decoration: BoxDecoration(
        color: appColors.cardBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // 标题栏
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("确认行程信息",
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: appColors.primaryText)),
              IconButton(
                icon: Icon(Icons.close, color: appColors.secondaryText),
                onPressed: () => Get.back(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 表单区域
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle("基本信息", appColors),
                  const SizedBox(height: 12),
                  _buildTextField("车次 / 航班号", _numberController, appColors,
                      icon: Icons.confirmation_number_outlined),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildTextField(
                              "出发城市", _depCityController, appColors,
                              icon: Icons.flight_takeoff)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _buildTextField(
                              "到达城市", _arrCityController, appColors,
                              icon: Icons.flight_land)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildTextField(
                              "出发站点", _depStationController, appColors)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _buildTextField(
                              "到达站点", _arrStationController, appColors)),
                    ],
                  ),

                  const SizedBox(height: 24),
                  _buildSectionTitle("时间信息", appColors),
                  const SizedBox(height: 12),
                  _buildTextField(
                      "出发日期 (YYYY-MM-DD)", _depDateController, appColors,
                      icon: Icons.calendar_today),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildTextField(
                              "出发时间", _depTimeController, appColors,
                              icon: Icons.access_time)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _buildTextField(
                              "到达时间", _arrTimeController, appColors,
                              icon: Icons.access_time_filled)),
                    ],
                  ),

                  const SizedBox(height: 24),
                  _buildSectionTitle("座位信息", appColors),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildTextField(
                              "席别", _seatClassController, appColors,
                              icon: Icons.chair)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _buildTextField(
                              "座位号", _seatDetailController, appColors,
                              icon: Icons.event_seat)),
                    ],
                  ),
                  const SizedBox(height: 40), // 底部留白
                ],
              ),
            ),
          ),

          // 底部按钮
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _onSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: appColors.primaryText,
                    foregroundColor: appColors.cardBackground,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          "确认保存",
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, AppThemeColors appColors) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: appColors.secondaryText,
      ),
    );
  }

  Widget _buildTextField(
      String label, TextEditingController controller, AppThemeColors appColors,
      {IconData? icon}) {
    return TextField(
      controller: controller,
      style: TextStyle(color: appColors.primaryText, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: appColors.secondaryText, fontSize: 13),
        prefixIcon: icon != null
            ? Icon(icon, color: appColors.secondaryText, size: 18)
            : null,
        filled: true,
        fillColor: appColors.backgroundColor.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        isDense: true,
      ),
    );
  }
}
