/// Device metadata stamped into each captured test record.
class DeviceSnapshot {
  const DeviceSnapshot({
    required this.platform,
    required this.manufacturer,
    required this.model,
    required this.operatingSystem,
    required this.osVersion,
    this.sdkInt,
  });

  final String platform;
  final String manufacturer;
  final String model;
  final String operatingSystem;
  final String osVersion;
  final int? sdkInt;

  Map<String, dynamic> toJson() {
    return {
      'platform': platform,
      'manufacturer': manufacturer,
      'model': model,
      'operatingSystem': operatingSystem,
      'osVersion': osVersion,
      'sdkInt': sdkInt,
    };
  }

  factory DeviceSnapshot.fromJson(Map<String, dynamic> json) {
    return DeviceSnapshot(
      platform: json['platform'] as String? ?? '',
      manufacturer: json['manufacturer'] as String? ?? '',
      model: json['model'] as String? ?? '',
      operatingSystem: json['operatingSystem'] as String? ?? '',
      osVersion: json['osVersion'] as String? ?? '',
      sdkInt: json['sdkInt'] as int?,
    );
  }
}
