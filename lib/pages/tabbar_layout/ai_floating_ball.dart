import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:journal/core/app_theme_colors.dart';
import 'package:journal/routers.dart';
import 'package:journal/util/sp_util.dart';

class AiFloatingBall extends StatefulWidget {
  const AiFloatingBall({super.key});

  @override
  State<AiFloatingBall> createState() => _AiFloatingBallState();
}

class _AiFloatingBallState extends State<AiFloatingBall> {
  static const double _size = 64;
  static const double _margin = 14;

  late bool _alignRight = SpUtil().getAiBallSide() != 'left';
  late double _topRatio = SpUtil().getAiBallTopRatio();
  bool _pressed = false;
  double? _dragLeft;
  double? _dragTop;
  double _viewWidth = 0;
  double _viewHeight = 0;
  double _minTop = 0;
  double _maxTop = 0;

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).extension<AppThemeColors>()!;

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewWidth = constraints.maxWidth;
        _viewHeight = constraints.maxHeight;
        _minTop = MediaQuery.paddingOf(context).top + 12;
        _maxTop = (_viewHeight - _size - _margin).clamp(
          _minTop,
          double.infinity,
        );

        final defaultTop =
            (_viewHeight * _topRatio - _size / 2).clamp(_minTop, _maxTop);
        final top = (_dragTop ?? defaultTop).clamp(_minTop, _maxTop);
        final defaultLeft = _alignRight
            ? (_viewWidth - _size - _margin).clamp(_margin, double.infinity)
            : _margin;
        final left =
            (_dragLeft ?? defaultLeft).clamp(_margin, _viewWidth - _size);

        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: left,
              top: top,
              child: Semantics(
                button: true,
                label: '打开 AI 会话',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => setState(() => _pressed = true),
                  onTapCancel: () => setState(() => _pressed = false),
                  onTap: () {
                    setState(() => _pressed = false);
                    HapticFeedback.lightImpact();
                    Get.toNamed(Routers.ChatDetailPageUrl);
                  },
                  onPanStart: (_) {
                    setState(() => _pressed = false);
                    _dragLeft = left;
                    _dragTop = top;
                  },
                  onPanUpdate: (details) {
                    setState(() {
                      _dragLeft =
                          ((_dragLeft ?? left) + details.delta.dx).clamp(
                        _margin,
                        _viewWidth - _size,
                      );
                      _dragTop = ((_dragTop ?? top) + details.delta.dy).clamp(
                        _minTop,
                        _maxTop,
                      );
                    });
                  },
                  onPanEnd: (_) {
                    final center = (_dragLeft ?? left) + _size / 2;
                    final side = center >= _viewWidth / 2 ? 'right' : 'left';
                    final savedTop = _dragTop ?? top;
                    setState(() {
                      _alignRight = side == 'right';
                      _topRatio = savedTop / _viewHeight;
                      _dragLeft = null;
                      _dragTop = null;
                    });
                    unawaited(SpUtil().saveAiBallPosition(
                      side: side,
                      topRatio: _topRatio,
                    ));
                  },
                  child: Container(
                    width: _size,
                    height: _size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: appColors.brandColor.withOpacity(0.18),
                          blurRadius: 22,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: AnimatedScale(
                      key: const ValueKey('ai-orb-press-scale'),
                      scale: _pressed ? 0.9 : 1,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutBack,
                      child: DecoratedBox(
                        key: const ValueKey('ai-orb-static-mark'),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: const Alignment(-0.3, -0.35),
                            radius: 0.95,
                            colors: [
                              appColors.brandColor.withOpacity(0.95),
                              appColors.mainButtonBg,
                            ],
                          ),
                        ),
                        child: Icon(
                          Icons.auto_awesome,
                          color: appColors.mainButtonIcon,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
