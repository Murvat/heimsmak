import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'session.dart';

class MarketState extends ChangeNotifier {
  MarketState() {
    api = ApiClient(session);
  }
  final session = Session();
  late final ApiClient api;
  late final _preferences = SharedPreferencesAsync();
  List<JsonObject> dishes = [];
  List<String> categories = [];
  List<String> districts = [];
  Set<String> saved = {};
  String district = '';
  JsonObject? profile;
  bool demoEnabled = false;
  bool get isCook => profile?['role'] == 'cook';

  Future<void> start() async {
    await session.restore();
    saved = (await _preferences.getStringList('saved-dishes') ?? []).toSet();
    district = await _preferences.getString('district') ?? '';
    try {
      if (await session.token() != null) await loadProfile();
    } catch (error) {
      // A stale token must not prevent public browsing.
      await session.signOut();
    }
    await refresh();
  }

  Future<void> refresh() async {
    final market =
        await api.request('/market', auth: profile != null) as JsonObject;
    dishes = (market['listings'] as List).cast<JsonObject>();
    categories = (market['categories'] as List).cast<String>();
    districts = (market['districts'] as List).cast<String>();
    demoEnabled = market['demoEnabled'] == true;
    if (!districts.contains(district)) district = '';
    notifyListeners();
  }

  Future<void> loadProfile() async {
    profile = (await api.request('/me') as JsonObject)['user'] as JsonObject?;
  }

  Future<void> setDistrict(String value) async {
    district = value;
    notifyListeners();
    await _preferences.setString('district', value);
  }

  Future<void> toggleSave(String id) async {
    if (!saved.remove(id)) saved.add(id);
    notifyListeners();
    await _preferences.setStringList('saved-dishes', saved.toList());
  }

  Future<void> signOut() async {
    await session.signOut();
    profile = null;
    notifyListeners();
    await refresh();
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }
}
