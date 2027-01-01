import 'dart:math';

const units = ['acre', 'cent', 'hectare'];
const soils = ['unknown', 'red', 'black', 'alluvial', 'sandy', 'clay'];
const irrigations = ['unknown', 'rainfed', 'well', 'borewell', 'canal', 'tank'];
const preferences = ['unsure', 'organic', 'conventional', 'mixed'];
const cropKeys = [
  'paddy', 'groundnut', 'tomato', 'sugarcane', 'banana', //
  'cotton', 'maize', 'coconut', 'turmeric', 'onion',
];

/// UUID v4. The client picks ids so that retries cannot create duplicates.
String newId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

String dateOnly(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Profile {
  const Profile({
    required this.name,
    this.state = 'Tamil Nadu',
    this.district = '',
    this.village = '',
    this.language = 'ta',
    this.preference = 'unsure',
  });

  final String name, state, district, village, language, preference;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        name: j['name'] as String,
        state: j['state'] as String,
        district: j['district'] as String,
        village: j['village'] as String,
        language: j['language'] as String,
        preference: j['farming_preference'] as String,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'state': state,
        'district': district,
        'village': village,
        'language': language,
        'farming_preference': preference,
      };
}

class Farm {
  const Farm({
    required this.id,
    required this.name,
    this.area,
    this.areaUnit = 'acre',
    this.location = '',
    this.soil = 'unknown',
    this.irrigation = 'unknown',
    this.crops = const [],
  });

  final String id, name, areaUnit, location, soil, irrigation;
  final double? area;
  final List<String> crops;

  factory Farm.fromJson(Map<String, dynamic> j) => Farm(
        id: j['id'] as String,
        name: j['name'] as String,
        area: (j['area'] as num?)?.toDouble(),
        areaUnit: j['area_unit'] as String,
        location: j['location'] as String,
        soil: j['soil_type'] as String,
        irrigation: j['irrigation'] as String,
        crops: (j['crops'] as List).cast<String>(),
      );

  /// Body for update. Create also sends [id].
  Map<String, dynamic> toJson() => {
        'name': name,
        'area': area,
        'area_unit': areaUnit,
        'location': location,
        'soil_type': soil,
        'irrigation': irrigation,
        'crops': crops,
      };
}

class FarmTask {
  const FarmTask({
    required this.id,
    required this.farmId,
    required this.title,
    required this.due,
    this.done = false,
  });

  final String id, farmId, title;
  final DateTime due;
  final bool done;

  factory FarmTask.fromJson(Map<String, dynamic> j) => FarmTask(
        id: j['id'] as String,
        farmId: j['farm_id'] as String,
        title: j['title'] as String,
        due: DateTime.parse(j['due_date'] as String),
        done: j['done'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farm_id': farmId,
        'title': title,
        'due_date': dateOnly(due),
        'done': done,
      };
}
