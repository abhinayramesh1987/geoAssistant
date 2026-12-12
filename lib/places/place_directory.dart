import 'dart:convert';

import 'package:http/http.dart' as http;

import '../engine/models.dart';

QuietKind? quietKindFromAmenity(String? amenity) {
  return switch (amenity) {
    'place_of_worship' => QuietKind.worship,
    'courthouse' => QuietKind.court,
    'library' => QuietKind.library,
    'townhall' => QuietKind.civic,
    'public_building' => QuietKind.civic,
    'funeral_hall' => QuietKind.funeral,
    'embassy' => QuietKind.embassy,
    'cinema' => QuietKind.cinema,
    'hospital' => QuietKind.hospital,
    'clinic' => QuietKind.hospital,
    _ => null,
  };
}

QuietKind? quietKindFromGoogleType(String type) {
  return switch (type) {
    'place_of_worship' || 'hindu_temple' || 'mosque' || 'church' || 'synagogue' => QuietKind.worship,
    'courthouse' => QuietKind.court,
    'library' => QuietKind.library,
    'local_government_office' || 'city_hall' => QuietKind.civic,
    'funeral_home' => QuietKind.funeral,
    'embassy' => QuietKind.embassy,
    'movie_theater' => QuietKind.cinema,
    'hospital' => QuietKind.hospital,
    _ => null,
  };
}

List<NearbyPlace> parseOverpass(Object? decoded) {
  if (decoded is! Map) return const [];
  final elements = decoded['elements'];
  if (elements is! List) return const [];
  final places = <NearbyPlace>[];
  for (final element in elements) {
    if (element is! Map) continue;
    final tags = element['tags'];
    if (tags is! Map) continue;
    final kind = quietKindFromAmenity(tags['amenity'] as String?);
    if (kind == null) continue;
    final lat = _coord(element['lat']) ?? _coord((element['center'] as Map?)?['lat']);
    final lon = _coord(element['lon']) ?? _coord((element['center'] as Map?)?['lon']);
    if (lat == null || lon == null) continue;
    final name = tags['name'] as String? ?? 'Quiet place';
    places.add(NearbyPlace(id: '${element['type']}/${element['id']}', name: name, lat: lat, lon: lon, kind: kind));
  }
  return places;
}

List<NearbyPlace> parseGooglePlaces(Object? decoded) {
  if (decoded is! Map) return const [];
  final items = decoded['places'];
  if (items is! List) return const [];
  final places = <NearbyPlace>[];
  for (final item in items) {
    if (item is! Map) continue;
    final types = item['types'];
    QuietKind? kind;
    if (types is List) {
      for (final type in types) {
        kind = quietKindFromGoogleType('$type');
        if (kind != null) break;
      }
    }
    if (kind == null) continue;
    final location = item['location'];
    if (location is! Map) continue;
    final lat = _coord(location['latitude']);
    final lon = _coord(location['longitude']);
    if (lat == null || lon == null) continue;
    final display = item['displayName'];
    final name = display is Map ? '${display['text'] ?? 'Quiet place'}' : 'Quiet place';
    places.add(NearbyPlace(id: '${item['id']}', name: name, lat: lat, lon: lon, kind: kind));
  }
  return places;
}

abstract class PlaceDirectory {
  Future<List<NearbyPlace>> nearby(double lat, double lon);
}

class OverpassDirectory implements PlaceDirectory {
  OverpassDirectory({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<List<NearbyPlace>> nearby(double lat, double lon) async {
    final query = '''
[out:json][timeout:12];
(
  node(around:60,$lat,$lon)[amenity~"place_of_worship|courthouse|library|townhall|public_building|funeral_hall|embassy|cinema|hospital|clinic"];
  way(around:60,$lat,$lon)[amenity~"place_of_worship|courthouse|library|townhall|public_building|funeral_hall|embassy|cinema|hospital|clinic"];
);
out center tags;
''';
    try {
      final response = await _client
          .post(Uri.parse('https://overpass-api.de/api/interpreter'), body: {'data': query})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return const [];
      return parseOverpass(jsonDecode(response.body));
    } catch (_) {
      return const [];
    }
  }
}

class GooglePlacesDirectory implements PlaceDirectory {
  GooglePlacesDirectory({required this.apiKey, http.Client? client}) : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  @override
  Future<List<NearbyPlace>> nearby(double lat, double lon) async {
    if (apiKey.isEmpty) return const [];
    try {
      final response = await _client
          .post(
            Uri.parse('https://places.googleapis.com/v1/places:searchNearby'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': apiKey,
              'X-Goog-FieldMask': 'places.id,places.displayName,places.types,places.location',
            },
            body: jsonEncode({
              'includedTypes': [
                'place_of_worship',
                'courthouse',
                'library',
                'local_government_office',
                'city_hall',
                'funeral_home',
                'embassy',
                'movie_theater',
                'hospital',
              ],
              'maxResultCount': 10,
              'locationRestriction': {
                'circle': {
                  'center': {'latitude': lat, 'longitude': lon},
                  'radius': 60,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return const [];
      return parseGooglePlaces(jsonDecode(response.body));
    } catch (_) {
      return const [];
    }
  }
}

class ChainedDirectory implements PlaceDirectory {
  ChainedDirectory({OverpassDirectory? overpass, GooglePlacesDirectory? google})
    : _overpass = overpass ?? OverpassDirectory(),
      _google = google ?? GooglePlacesDirectory(apiKey: const String.fromEnvironment('PLACES_API_KEY'));

  final PlaceDirectory _overpass;
  final PlaceDirectory _google;

  @override
  Future<List<NearbyPlace>> nearby(double lat, double lon) async {
    final open = await _overpass.nearby(lat, lon);
    if (open.isNotEmpty) return open;
    return _google.nearby(lat, lon);
  }
}

double? _coord(Object? value) {
  if (value is num) return value.toDouble();
  return null;
}
