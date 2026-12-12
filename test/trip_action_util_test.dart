import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/trip_card_model.dart';
import 'package:journal/pages/mission_dashboard/util/trip_action_util.dart';
import 'package:map_launcher/map_launcher.dart';

void main() {
  TripModel buildTrip() => TripModel.fromJson({
        'id': 12,
        'type': 'Train',
        'status': 'Pending',
        'index_order': 0,
        'transport': {'number': 'G1234', 'duration': '2小时18分'},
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
        'finance': {'seat_class': '二等座', 'seat_detail': '12车05A'},
        'meta': {'remark': ''},
      });

  group('TripActionUtil', () {
    test('uses the departure station as the navigation destination', () {
      final trip = buildTrip();
      expect(TripActionUtil.navigationDestination(trip), '上海虹桥站');

      trip.depStation = '北京南站';
      trip.depCity = '北京';
      expect(TripActionUtil.navigationDestination(trip), '北京南站');
    });

    test('builds an Apple Maps address route', () {
      final uri = TripActionUtil.buildMapsUri(MapType.apple, '上海虹桥站');

      expect(uri.host, 'maps.apple.com');
      expect(uri.queryParameters['daddr'], '上海虹桥站');
      expect(uri.queryParameters['dirflg'], 'd');
    });

    test('builds a 12306 route and date query', () {
      final trip = buildTrip();
      final uri = TripActionUtil.buildTrainQueryUri(trip);

      expect(uri.host, 'kyfw.12306.cn');
      expect(uri.path, '/otn/leftTicket/init');
      expect(uri.queryParameters['linktypeid'], 'dc');
      expect(uri.queryParameters['fs'], '上海虹桥站');
      expect(uri.queryParameters['ts'], '北京南站');
      expect(uri.queryParameters['date'], '2026-12-20');
      expect(uri.queryParameters['flag'], 'N,N,Y');
    });

    test('builds a Ctrip train route and date query', () {
      final trip = buildTrip();
      final uri = TripActionUtil.buildCtripTrainQueryUri(trip);

      expect(uri.host, 'trains.ctrip.com');
      expect(uri.path, '/webapp/train/list');
      expect(uri.queryParameters['dStationName'], '上海虹桥站');
      expect(uri.queryParameters['aStationName'], '北京南站');
      expect(uri.queryParameters['dDate'], '2026-12-20');
    });
  });
}
