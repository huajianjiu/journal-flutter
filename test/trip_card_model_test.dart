import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/trip_card_model.dart';

void main() {
  group('TripModel', () {
    test('parses the nested travel API contract', () {
      final trip = TripModel.fromJson({
        'id': 12,
        'type': 'Train',
        'status': 'Pending',
        'index_order': 3,
        'transport': {
          'number': 'G1234',
          'duration': '2小时18分',
        },
        'departure': {
          'city': '上海',
          'station_airport': '虹桥站',
          'time': '08:15',
          'date': '2026-12-20',
          'gate_platform': '8A',
        },
        'arrival': {
          'city': '北京',
          'station_airport': '北京南站',
          'time': '10:33',
          'day_diff': 0,
        },
        'finance': {
          'seat_class': '二等座',
          'seat_detail': '12车05A',
        },
        'meta': {
          'remark': '带身份证',
        },
      });

      expect(trip.id, 12);
      expect(trip.indexOrder, 3);
      expect(trip.type, 'Train');
      expect(trip.status, 'Pending');
      expect(trip.number, 'G1234');
      expect(trip.duration, '2小时18分');
      expect(trip.depCity, '上海');
      expect(trip.depStation, '虹桥站');
      expect(trip.depTime, '08:15');
      expect(trip.depDate, '2026-12-20');
      expect(trip.depGate, '8A');
      expect(trip.arrCity, '北京');
      expect(trip.arrStation, '北京南站');
      expect(trip.arrTime, '10:33');
      expect(trip.dayDiff, 0);
      expect(trip.seatClass, '二等座');
      expect(trip.seatDetail, '12车05A');
      expect(trip.remark, '带身份证');
    });

    test('does not crash when nested objects are absent or malformed', () {
      final trip = TripModel.fromJson({
        'id': '12',
        'index_order': '4',
        'transport': null,
        'departure': 'bad',
        'arrival': <String, dynamic>{},
        'finance': 1,
        'meta': [],
      });

      expect(trip.id, 12);
      expect(trip.indexOrder, 4);
      expect(trip.type, 'Train');
      expect(trip.status, 'Pending');
      expect(trip.number, '');
      expect(trip.depTime, '00:00');
      expect(trip.arrTime, '00:00');
      expect(trip.dayDiff, 0);
      expect(trip.seatClass, isNull);
      expect(trip.remark, isNull);
    });

    test('uses safe defaults for an empty object', () {
      final trip = TripModel.fromJson(const <String, dynamic>{});

      expect(trip.id, isNull);
      expect(trip.indexOrder, isNull);
      expect(trip.type, 'Train');
      expect(trip.status, 'Pending');
      expect(trip.number, '');
      expect(trip.duration, '');
      expect(trip.depCity, '');
      expect(trip.depTime, '00:00');
      expect(trip.depDate, '');
      expect(trip.arrCity, '');
      expect(trip.arrTime, '00:00');
      expect(trip.dayDiff, 0);
      expect(trip.seatClass, isNull);
      expect(trip.seatDetail, isNull);
      expect(trip.remark, isNull);
    });

    test('serializes every nested field expected by the API', () {
      final trip = TripModel.fromJson({
        'type': 'Flight',
        'status': 'Pending',
        'transport': {'number': 'MU5101', 'duration': '2小时'},
        'departure': {
          'city': '上海',
          'station_airport': '浦东机场',
          'time': '09:10',
          'date': '2026-12-21',
          'gate_platform': 'A12',
        },
        'arrival': {
          'city': '北京',
          'station_airport': '首都机场',
          'time': '11:25',
          'day_diff': 0,
        },
        'finance': {'seat_class': '经济舱', 'seat_detail': '18A'},
        'meta': {'remark': '提前值机'},
      });
      trip.indexOrder = 1;

      final json = trip.toJson();

      expect(json, {
        'id': null,
        'type': 'Flight',
        'index_order': 1,
        'status': 'Pending',
        'transport': {
          'number': 'MU5101',
          'duration': '2小时',
        },
        'departure': {
          'city': '上海',
          'station_airport': '浦东机场',
          'time': '09:10',
          'date': '2026-12-21',
          'gate_platform': 'A12',
        },
        'arrival': {
          'city': '北京',
          'station_airport': '首都机场',
          'time': '11:25',
          'day_diff': 0,
        },
        'finance': {
          'seat_class': '经济舱',
          'seat_detail': '18A',
        },
        'meta': {
          'remark': '提前值机',
        },
      });
    });
  });
}
