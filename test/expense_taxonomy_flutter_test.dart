import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/merge_candidate.dart';
import 'package:journal/pages/lab/controller.dart';

void main() {
  test('expense/all data:null is a safe empty list', () async {
    final service = ExpenseService(
      request: (method, path) async => {
        'code': 0,
        'data': null,
      },
    );

    expect(await service.getAllExpenses(), isEmpty);
  });

  test('expense/all business failure throws instead of dereferencing null',
      () async {
    final service = ExpenseService(
      request: (method, path) async => {
        'code': 405,
        'msg': '无资源访问权限，或不存在',
        'data': null,
      },
    );

    await expectLater(service.getAllExpenses(), throwsA(isA<StateError>()));
  });

  test('merge suggestion handles missing candidates defensively', () {
    final suggestion = MergeSuggestion.fromJson({
      'id': 'stable',
      'targetName': '餐饮',
      'reason': '规范化后为同一分类',
      'candidates': null,
    });

    expect(suggestion.targetName, '餐饮');
    expect(suggestion.candidates, isEmpty);
  });
}
