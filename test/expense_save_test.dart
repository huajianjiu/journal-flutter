import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/expense.dart';
import 'package:journal/pages/expense/controller.dart';

void main() {
  test('new expense requires account, label, category and amount', () {
    final expense = Expense.empty();

    expect(validateExpenseForSave(expense), '请选择所属账本');
    expense.activityId = 'activity';
    expect(validateExpenseForSave(expense), '请输入商品或事项');
    expense.label = '午餐';
    expect(validateExpenseForSave(expense), '请选择分类');
    expense.type = '美食';
    expect(validateExpenseForSave(expense), '请输入正确的金额');
    expense.price = 18;

    expect(validateExpenseForSave(expense), isNull);
  });
}
