// 文件路径: lib/pages/mission_dashboard/util/trip_action_util.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:journal/core/app_theme_colors.dart';
import 'package:journal/models/trip_card_model.dart';
import 'package:map_launcher/map_launcher.dart';
import 'package:url_launcher/url_launcher.dart';

class TripActionUtil {
  /// 统一跳转入口
  static Future<void> launchApp(
    BuildContext context,
    String type, {
    required TripModel trip,
  }) async {
    if (type == 'map') {
      await _openMapsSheet(context, trip);
    } else if (type == '12306') {
      await _openExternal(
        context,
        buildTrainQueryUri(trip),
        fallbackUri: Uri.https("www.12306.cn", "/"),
      );
    } else if (type == 'ctrip') {
      await _openExternal(
        context,
        buildCtripTrainQueryUri(trip),
        fallbackUri: Uri.https("m.ctrip.com", "/"),
      );
    }
  }

  /// 出发站优先；站点未包含城市时补全城市，方便地图直接按地址搜索。
  static String navigationDestination(TripModel trip) {
    return _stationName(trip.depCity, trip.depStation);
  }

  static Uri buildTrainQueryUri(TripModel trip) {
    final departure = navigationDestination(trip);
    final arrival = _stationName(trip.arrCity, trip.arrStation);

    if (departure.isEmpty ||
        arrival.isEmpty ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trip.depDate)) {
      return Uri.https("www.12306.cn", "/");
    }

    return Uri.https("kyfw.12306.cn", "/otn/leftTicket/init", {
      "linktypeid": "dc",
      "fs": departure,
      "ts": arrival,
      "date": trip.depDate,
      "flag": "N,N,Y",
    });
  }

  static Uri buildCtripTrainQueryUri(TripModel trip) {
    final departure = navigationDestination(trip);
    final arrival = _stationName(trip.arrCity, trip.arrStation);
    if (departure.isEmpty || arrival.isEmpty) {
      return Uri.https("m.ctrip.com", "/");
    }
    return Uri.https("trains.ctrip.com", "/webapp/train/list", {
      "dStationName": departure,
      "aStationName": arrival,
      "dDate": trip.depDate,
      "ticketType": "1",
    });
  }

  static String _stationName(String cityValue, String? stationValue) {
    final station = stationValue?.trim() ?? "";
    final city = cityValue.trim();
    if (station.isEmpty) return city;
    if (city.isEmpty || station.contains(city)) return station;
    return "$city$station";
  }

  static Uri buildMapsUri(MapType mapType, String destination) {
    switch (mapType) {
      case MapType.apple:
        return Uri.https("maps.apple.com", "/", {
          "daddr": destination,
          "dirflg": "d",
        });
      case MapType.google:
      case MapType.googleGo:
        return Uri.https("www.google.com", "/maps/dir/", {
          "api": "1",
          "destination": destination,
          "travelmode": "driving",
        });
      case MapType.amap:
        return Uri(
          scheme: Platform.isIOS ? "iosamap" : "amapuri",
          host: Platform.isIOS ? "path" : "route",
          path: Platform.isIOS ? null : "/plan/",
          queryParameters: {
            "sourceApplication": "top.huajianjiu.journal",
            "dname": destination,
            "dev": "0",
            "t": "0",
          },
        );
      case MapType.baidu:
        return Uri(
          scheme: "baidumap",
          host: "map",
          path: "/direction",
          queryParameters: {
            "destination": destination,
            "mode": "driving",
            "src": "ios.top.huajianjiu.journal",
          },
        );
      case MapType.tencent:
        return Uri.https("apis.map.qq.com", "/tools/routeplan", {
          "eword": destination,
          "referer": "top.huajianjiu.journal",
        });
      default:
        return _systemMapUri(destination);
    }
  }

  static Uri _systemMapUri(String destination) {
    if (Platform.isIOS) {
      return Uri.https("maps.apple.com", "/", {"daddr": destination});
    }
    return Uri(
      scheme: "geo",
      path: "0,0",
      queryParameters: {"q": destination},
    );
  }

  /// 内部方法：处理外部跳转
  static Future<void> _openExternal(
    BuildContext context,
    Uri uri, {
    required Uri fallbackUri,
  }) async {
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {
      // 继续尝试网页回退。
    }

    try {
      if (await canLaunchUrl(fallbackUri)) {
        await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {
      // 统一在下方提示。
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("无法打开链接: $fallbackUri")),
      );
    }
  }

  /// 内部方法：打开地图选择 Sheet
  static Future<void> _openMapsSheet(
    BuildContext context,
    TripModel trip,
  ) async {
    try {
      final destination = navigationDestination(trip);
      if (destination.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("行程缺少出发站或出发城市")),
          );
        }
        return;
      }
      final title = "前往 $destination";
      final availableMaps = await MapLauncher.installedMaps;

      if (context.mounted) {
        final appColors = Theme.of(context).extension<AppThemeColors>()!;

        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          builder: (BuildContext sheetContext) {
            return Container(
              decoration: BoxDecoration(
                color: appColors.cardBackground,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: appColors.primaryText)),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Icon(Icons.close,
                                color: appColors.secondaryText, size: 22),
                          )
                        ],
                      ),
                    ),
                    Divider(height: 1, color: Colors.grey.withOpacity(0.1)),
                    if (availableMaps.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text("未检测到已安装的地图应用",
                            style: TextStyle(color: appColors.secondaryText)),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: availableMaps.length,
                        itemBuilder: (context, index) {
                          final map = availableMaps[index];
                          return InkWell(
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _openExternal(
                                context,
                                buildMapsUri(map.mapType, destination),
                                fallbackUri: _systemMapUri(destination),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _translateMapName(map.mapName),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: appColors.primaryText,
                                      ),
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_ios,
                                      size: 14,
                                      color: appColors.secondaryText
                                          .withOpacity(0.5)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        );
      }
    } catch (e) {
      print("Map launcher error: $e");
    }
  }

  static String _translateMapName(String mapName) {
    switch (mapName) {
      case "Google Maps":
        return "Google 地图";
      case "Apple Maps":
        return "Apple 地图";
      case "Amap":
        return "高德地图";
      case "Baidu Maps":
        return "百度地图";
      case "Tencent Maps":
        return "腾讯地图";
      default:
        return mapName;
    }
  }
}
