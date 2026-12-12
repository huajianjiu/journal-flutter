import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:journal/routers.dart';
import 'package:journal/util/avatar_image_provider.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

Widget buildAvatar(types.User author) {
  return GestureDetector(
    onTap: () {
      if (author.imageUrl != null && author.imageUrl!.startsWith("http")) {
        Get.toNamed(Routers.AIConfigPageUrl);
      }
    },
    child: Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ClipOval(
        child: CircleAvatar(
          child: Image(image: avatarImageProvider(author.imageUrl)),
        ),
      ),
    ),
  );
}
