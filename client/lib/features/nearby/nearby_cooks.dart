import '../../core/api_client.dart';

class NearbyCook {
  NearbyCook(this.profile, this.coverImage);
  final JsonObject profile;
  final String coverImage;
  int dishCount = 0;
}

List<NearbyCook> nearbyCooks(Iterable<JsonObject> dishes, String district) {
  final cooks = <String, NearbyCook>{};
  for (final dish in dishes) {
    final cook = dish['cook'] as JsonObject;
    if (district.isNotEmpty && cook['district'] != district) continue;
    final entry = cooks.putIfAbsent(
      cook['id'] as String,
      () => NearbyCook(cook, dish['image'] as String),
    );
    entry.dishCount++;
  }
  return cooks.values.toList(growable: false);
}
