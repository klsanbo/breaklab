import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

import '../../models/device_snapshot.dart';

/// Reads current device details for capture ledger stamping.
class DeviceSnapshotService {
  DeviceSnapshotService({DeviceInfoPlugin? plugin})
    : _plugin = plugin ?? DeviceInfoPlugin();

  final DeviceInfoPlugin _plugin;

  Future<DeviceSnapshot> readCurrentDevice() async {
    if (Platform.isAndroid) {
      final info = await _plugin.androidInfo;
      return DeviceSnapshot(
        platform: 'android',
        manufacturer: info.manufacturer,
        model: '${info.manufacturer} ${info.model}'.trim(),
        operatingSystem: 'Android',
        osVersion: info.version.release,
        sdkInt: info.version.sdkInt,
      );
    }

    if (Platform.isIOS) {
      final info = await _plugin.iosInfo;
      final model = info.modelName.isEmpty ? info.model : info.modelName;
      return DeviceSnapshot(
        platform: 'ios',
        manufacturer: 'Apple',
        model: model,
        operatingSystem: info.systemName,
        osVersion: info.systemVersion,
      );
    }

    return DeviceSnapshot(
      platform: Platform.operatingSystem,
      manufacturer: '',
      model: Platform.localHostname,
      operatingSystem: Platform.operatingSystem,
      osVersion: Platform.operatingSystemVersion,
    );
  }
}
