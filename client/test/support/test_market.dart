import 'package:heimsmak/core/market_state.dart';

class TestMarket extends MarketState {
  TestMarket() {
    districts = ['Mokotów', 'Wola'];
    categories = ['Main dishes'];
    dishes = [
      dish('1', 'Pierogi', 'Ania K.', 'Mokotów'),
      dish('2', 'Tomato soup', 'Ola M.', 'Wola'),
    ];
  }

  static Map<String, dynamic> dish(
    String id,
    String name,
    String cook,
    String district,
  ) => {
    'id': id,
    'name': name,
    'price': 2700,
    'category': 'Main dishes',
    'description': 'Homemade.',
    'allergens': 'Wheat',
    'image': '',
    'cook': {'id': 'cook-$id', 'name': cook, 'district': district},
  };

  @override
  Future<void> setDistrict(String value) async {
    district = value;
    notifyListeners();
  }
}
