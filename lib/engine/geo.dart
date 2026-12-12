import 'dart:math' as math;

import 'thresholds.dart';

class LatLng {
  final double lat;
  final double lon;

  const LatLng(this.lat, this.lon);

  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon};

  static LatLng fromJson(Map<String, dynamic> json) {
    return LatLng(_asDouble(json['lat']), _asDouble(json['lon']));
  }
}

double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const earth = 6371000.0;
  final p1 = _rad(lat1);
  final p2 = _rad(lat2);
  final dp = _rad(lat2 - lat1);
  final dl = _rad(lon2 - lon1);
  final a =
      math.sin(dp / 2) * math.sin(dp / 2) +
      math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
  return 2 * earth * math.asin(math.min(1, math.sqrt(a)));
}

LatLng offsetMeters(double lat, double lon, double northMeters, double eastMeters) {
  final dLat = northMeters / 111320.0;
  final cosLat = math.cos(lat * math.pi / 180);
  final dLon = eastMeters / (111320.0 * (cosLat == 0 ? 1 : cosLat));
  return LatLng(lat + dLat, lon + dLon);
}

double stddevMeters(List<LatLng> points) {
  if (points.isEmpty) return 0;
  var lat = 0.0;
  var lon = 0.0;
  for (final point in points) {
    lat += point.lat;
    lon += point.lon;
  }
  final center = LatLng(lat / points.length, lon / points.length);
  var sumSq = 0.0;
  for (final point in points) {
    final d = distanceMeters(center.lat, center.lon, point.lat, point.lon);
    sumSq += d * d;
  }
  return math.sqrt(sumSq / points.length);
}

/// Classifies an access point from how far its sightings spread.
/// Fewer than [Thresholds.hotspotMinObs] sightings stay unknown.
/// Stddev at or under the fixed bound is a router. Stddev at or over the
/// mobile bound is a portable hotspot. Anything between stays unknown.
String classifyStdDev(int count, double stddev, Thresholds thresholds) {
  if (count < thresholds.hotspotMinObs) return 'unknown';
  if (stddev <= thresholds.hotspotFixedStdM) return 'fixed';
  if (stddev >= thresholds.hotspotMobileStdM) return 'mobile';
  return 'unknown';
}

String classifyPoints(List<LatLng> points, Thresholds thresholds) {
  return classifyStdDev(points.length, stddevMeters(points), thresholds);
}

String dayKey(DateTime time) {
  final month = time.month.toString().padLeft(2, '0');
  final day = time.day.toString().padLeft(2, '0');
  return '${time.year}-$month-$day';
}

bool isWeekday(DateTime time) => time.weekday >= DateTime.monday && time.weekday <= DateTime.friday;

bool isNightHour(int hour) => hour >= 22 || hour < 8;

Duration nightOverlap(DateTime start, DateTime end) {
  if (!end.isAfter(start)) return Duration.zero;
  var cursor = DateTime(start.year, start.month, start.day, start.hour, start.minute);
  final stop = DateTime(end.year, end.month, end.day, end.hour, end.minute);
  var minutes = 0;
  while (cursor.isBefore(stop)) {
    if (isNightHour(cursor.hour)) minutes += 1;
    cursor = cursor.add(const Duration(minutes: 1));
  }
  return Duration(minutes: minutes);
}

bool homeAskWindow(DateTime time) {
  final hour = time.hour;
  return (hour >= 8 && hour < 10) || (hour >= 18 && hour < 22);
}

bool baseAskWindow(DateTime time) => time.hour >= 8 && time.hour < 18;

bool inQuietHours(Thresholds thresholds, DateTime time) {
  final start = thresholds.quietStartHour;
  final end = thresholds.quietEndHour;
  if (start == null || end == null || start == end) return false;
  final hour = time.hour;
  if (start < end) return hour >= start && hour < end;
  return hour >= start || hour < end;
}

double percentile90(List<double> values) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  final index = (sorted.length * 0.9).ceil() - 1;
  return sorted[index.clamp(0, sorted.length - 1)];
}

double _rad(double degrees) => degrees * math.pi / 180;

double _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  throw FormatException('Expected a number, got $value');
}
