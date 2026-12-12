import 'package:journal/models/user.dart';

User userWithAvatarUrl(User current, String avatarUrl) {
  return User.fromJson({
    ...current.toJson(),
    'avatarUrl': avatarUrl,
  });
}
