import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:journal/core/app_theme_colors.dart';
import 'package:markdown/markdown.dart' as md;
import '../controller.dart';

class AiAnalysisCard extends GetView<ChartsController> {
  const AiAnalysisCard({super.key});

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).extension<AppThemeColors>()!;

    return Obx(() {
      // 1. 显示分析结果
      if (controller.judgeString.value.isNotEmpty) {
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            // 使用主色的极低透明度渐变，模拟高级磨砂质感
            gradient: LinearGradient(
              colors: [
                appColors.primaryText.withOpacity(0.08),
                appColors.primaryText.withOpacity(0.02),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(
                color: appColors.primaryText.withOpacity(0.05), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, size: 16, color: Colors.amber),
                  SizedBox(width: 8.w),
                  Text(
                    "本周 AI 洞察",
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: appColors.primaryText,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              MarkdownBody(
                data: controller.judgeString.value,
                selectable: true,
                builders: buildAiMarkdownBuilders(
                  TextStyle(
                    fontSize: 14.sp,
                    color: appColors.primaryText,
                  ),
                ),
                extensionSet: aiMarkdownExtensionSet(),
                styleSheet: MarkdownStyleSheet.fromTheme(
                  Theme.of(context),
                ).copyWith(
                  p: TextStyle(
                    fontSize: 14.sp,
                    color: appColors.primaryText.withOpacity(0.8),
                    height: 1.6,
                  ),
                  strong: TextStyle(
                    fontSize: 14.sp,
                    color: appColors.primaryText,
                    fontWeight: FontWeight.w700,
                    height: 1.6,
                  ),
                  listBullet: TextStyle(
                    fontSize: 14.sp,
                    color: appColors.primaryText.withOpacity(0.8),
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      // 2. 显示 Loading 状态
      if (controller.isAnalyzing.value) {
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 20.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: appColors.primaryText),
                ),
                SizedBox(width: 12.w),
                Text("AI 正在分析本周数据...",
                    style: TextStyle(
                        color: appColors.secondaryText, fontSize: 13.sp)),
              ],
            ),
          ),
        );
      }

      // 3. 默认不显示
      return const SizedBox();
    });
  }
}

md.ExtensionSet aiMarkdownExtensionSet() {
  return md.ExtensionSet(
    [
      ...md.ExtensionSet.gitHubFlavored.blockSyntaxes,
      LatexBlockSyntax(),
    ],
    [
      ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
      LatexInlineSyntax(),
    ],
  );
}

Map<String, MarkdownElementBuilder> buildAiMarkdownBuilders(
  TextStyle textStyle,
) {
  return {
    'latex': LatexElementBuilder(
      textStyle: textStyle,
      textScaleFactor: 1,
    ),
  };
}
