import 'package:json_annotation/json_annotation.dart';

part 'user.g.dart';

@JsonSerializable()
class User {
  String userId;
  String nickname;
  String? openid;
  bool vip;
  String? telephone;
  String avatarUrl;
  String createTime;
  // 开场白
  String? openingStatement;

  // 称呼
  String? salutation;

  // 关系
  String? relationship;

  // 性格
  String? personality;

  String? aiAvatarUrl;

  String? currentActivityId;

  User(
      {required this.userId,
      required this.nickname,
      required this.createTime,
      this.openid,
      required this.vip,
      this.openingStatement,
      this.salutation,
      this.relationship,
      this.personality,
      this.telephone,
      this.currentActivityId,
      this.aiAvatarUrl,
      required this.avatarUrl});

  // JSON serialization logic
  factory User.fromJson(Map<String, dynamic> json) {
    final safeJson = Map<String, dynamic>.from(json);
    safeJson['userId'] = json['userId']?.toString() ?? '';
    safeJson['nickname'] = json['nickname']?.toString() ?? '';
    safeJson['createTime'] = json['createTime']?.toString() ?? '';
    safeJson['avatarUrl'] = json['avatarUrl']?.toString() ?? '';
    final vip = json['vip'];
    safeJson['vip'] = vip is bool ? vip : vip == 1 || vip == '1';
    return _$UserFromJson(safeJson);
  }

  Map<String, dynamic> toJson() => _$UserToJson(this);
}
