import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/trip.dart';

void main() {
  test('Trip.fromJson handles empty and missing itemList defensively', () {
    final trip = Trip.fromJson({});

    expect(trip.id, 0);
    expect(trip.name, '');
    expect(trip.isCurrent, isFalse);
    expect(trip.itemList, isEmpty);
  });
}
