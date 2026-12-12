import 'package:flutter_test/flutter_test.dart';
import 'package:manage_mobile/engine/models.dart';
import 'package:manage_mobile/places/place_directory.dart';

void main() {
  test('overpass keeps quiet amenities and ignores a street name', () {
    final places = parseOverpass({
      'elements': [
        {
          'type': 'node',
          'id': 10,
          'lat': 12.97,
          'lon': 77.59,
          'tags': {'name': 'Temple Street', 'highway': 'residential'},
        },
        {
          'type': 'way',
          'id': 11,
          'center': {'lat': 12.971, 'lon': 77.591},
          'tags': {'amenity': 'place_of_worship', 'name': 'Sri Temple'},
        },
        {
          'type': 'node',
          'id': 12,
          'lat': 12.972,
          'lon': 77.592,
          'tags': {'amenity': 'hospital', 'name': 'City Hospital'},
        },
      ],
    });
    expect(places.map((place) => place.kind), [QuietKind.worship, QuietKind.hospital]);
    expect(places.first.name, 'Sri Temple');
    expect(places.first.id, 'way/11');
  });

  test('google places uses the first quiet type', () {
    final places = parseGooglePlaces({
      'places': [
        {
          'id': 'abc',
          'types': ['shopping_mall', 'point_of_interest'],
          'displayName': {'text': 'Mall'},
          'location': {'latitude': 1, 'longitude': 2},
        },
        {
          'id': 'court',
          'types': ['courthouse'],
          'displayName': {'text': 'City Court'},
          'location': {'latitude': 1.1, 'longitude': 2.1},
        },
      ],
    });
    expect(places, hasLength(1));
    expect(places.single.kind, QuietKind.court);
    expect(places.single.name, 'City Court');
  });
}
