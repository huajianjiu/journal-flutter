import 'package:flutter/material.dart';

const String kDefaultAvatarAsset = 'assets/icons/img_avatar_new.png';
const String _legacyBrokenAvatarUrl =
    'https://cdn.uuorb.com/blog/suyu_LOGO_Full.png';

ImageProvider<Object> avatarImageProvider(String? avatarUrl) {
  final value = avatarUrl?.trim();
  if (value == null ||
      value.isEmpty ||
      value == _legacyBrokenAvatarUrl ||
      value.startsWith('assets/')) {
    return const AssetImage(kDefaultAvatarAsset);
  }
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return NetworkImage(value);
  }
  return const AssetImage(kDefaultAvatarAsset);
}
