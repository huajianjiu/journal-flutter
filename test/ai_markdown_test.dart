import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal/pages/charts/widgets/ai_analysis_card.dart';

void main() {
  testWidgets('AI markdown renders bold text without markers', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: MarkdownBody(data: '**食物支出（美食类）：**'),
      ),
    ));

    final richText =
        tester.widgetList<RichText>(find.byType(RichText)).toList();
    final rendered = richText.map((item) => item.text.toPlainText()).join();
    expect(rendered, contains('食物支出（美食类）：'));
    expect(rendered, isNot(contains('**')));
  });

  testWidgets('AI markdown renders LaTeX formulas without source markers',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MarkdownBody(
          data:
              r'3. 恩格尔系数： [ \text{恩格尔系数} = \frac{75.0}{95.0} \times 100% \approx 78.95% ]',
          builders: buildAiMarkdownBuilders(const TextStyle()),
          extensionSet: aiMarkdownExtensionSet(),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsOneWidget);
    final richText =
        tester.widgetList<RichText>(find.byType(RichText)).toList();
    final rendered = richText.map((item) => item.text.toPlainText()).join();
    expect(rendered, isNot(contains(r'\frac')));
    expect(rendered, isNot(contains(r'\text')));
    expect(rendered, isNot(contains(r'\[')));
    expect(rendered, isNot(contains(r'\]')));
  });
}
