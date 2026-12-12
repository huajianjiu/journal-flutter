class TripModel {
  int? id;
  String type;
  String status;
  String number;
  String duration;
  String depCity;
  String? depStation;
  String depTime;
  String depDate;
  String? depGate;
  String arrCity;
  String? arrStation;
  String arrTime;
  int dayDiff;
  String? seatClass;
  String? seatDetail;
  String? remark;
  int? indexOrder;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'index_order': indexOrder,
      'status': status,
      'transport': {
        'number': number,
        'duration': duration,
      },
      'departure': {
        'city': depCity,
        'station_airport': depStation,
        'time': depTime,
        'date': depDate,
        'gate_platform': depGate,
      },
      'arrival': {
        'city': arrCity,
        'station_airport': arrStation,
        'time': arrTime,
        'day_diff': dayDiff,
      },
      'finance': {
        'seat_class': seatClass,
        'seat_detail': seatDetail,
      },
      'meta': {
        'remark': remark,
      },
    };
  }

  TripModel.fromJson(Map<String, dynamic> json)
      : id = _asInt(json['id']),
        indexOrder = _asInt(json['index_order']),
        type = _asString(json['type'], 'Train'),
        status = _asString(json['status'], 'Pending'),
        number = _asString(_object(json['transport'])['number']),
        duration = _asString(_object(json['transport'])['duration']),
        depCity = _asString(_object(json['departure'])['city']),
        depStation =
            _asNullableString(_object(json['departure'])['station_airport']),
        depTime = _asString(_object(json['departure'])['time'], '00:00'),
        depDate = _asString(_object(json['departure'])['date']),
        depGate =
            _asNullableString(_object(json['departure'])['gate_platform']),
        arrCity = _asString(_object(json['arrival'])['city']),
        arrStation =
            _asNullableString(_object(json['arrival'])['station_airport']),
        arrTime = _asString(_object(json['arrival'])['time'], '00:00'),
        dayDiff = _asInt(_object(json['arrival'])['day_diff']) ?? 0,
        seatClass = _asNullableString(_object(json['finance'])['seat_class']),
        seatDetail = _asNullableString(_object(json['finance'])['seat_detail']),
        remark = _asNullableString(_object(json['meta'])['remark']);

  static Map<dynamic, dynamic> _object(dynamic value) {
    return value is Map ? value : const <dynamic, dynamic>{};
  }

  static String _asString(dynamic value, [String fallback = '']) {
    if (value == null) {
      return fallback;
    }
    return value.toString();
  }

  static String? _asNullableString(dynamic value) {
    return value?.toString();
  }

  static int? _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return value == null ? null : int.tryParse(value.toString());
  }
}
