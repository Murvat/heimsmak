// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/market_state.dart';
import '../../core/widgets.dart';
import 'nearby_cooks.dart';
import 'warsaw_districts.dart';

class NearbyMapScreen extends StatefulWidget {
  const NearbyMapScreen(
    this.market, {
    super.key,
    required this.openMenu,
    required this.messageCook,
    this.tileProvider,
  });

  final MarketState market;
  final TileProvider? tileProvider;
  final void Function(BuildContext, JsonObject) openMenu;
  final void Function(BuildContext, JsonObject) messageCook;

  @override
  State<NearbyMapScreen> createState() => _NearbyMapScreenState();
}

class _NearbyMapScreenState extends State<NearbyMapScreen> {
  static const _warsawCenter = LatLng(52.2297, 21.0511);
  static final _cityOverview = CameraFit.bounds(
    bounds: LatLngBounds.fromPoints(warsawDistrictCenters.values.toList()),
    padding: const EdgeInsets.fromLTRB(25, 25, 25, 50),
  );
  final _map = MapController();
  bool _mapReady = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _center(String district) {
    if (!_mapReady) return;
    final point = warsawDistrictCenters[district];
    if (point == null) {
      _map.fitCamera(_cityOverview);
    } else {
      _map.move(point, 11.6);
    }
  }

  Future<void> _select(String district, {bool center = false}) async {
    if (center) _center(district);
    try {
      await widget.market.setDistrict(district);
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.market,
    builder: (context, _) {
      final market = widget.market;
      final selected = market.district;
      final districtCooks = nearbyCooks(market.dishes, selected);
      final activeDistricts = nearbyCooks(
        market.dishes,
        '',
      ).map((cook) => cook.profile['district']).toSet();

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Cooks near you',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          const Text(
            'Pick a Warsaw district to find local menus. Pins mark district centers.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey(selected),
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Warsaw district',
              prefixIcon: Icon(Icons.location_on_outlined),
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('All districts')),
              for (final district in market.districts)
                DropdownMenuItem(value: district, child: Text(district)),
            ],
            onChanged: (value) => _select(value ?? '', center: true),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 320,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter:
                      warsawDistrictCenters[selected] ?? _warsawCenter,
                  initialZoom: 11.6,
                  initialCameraFit: warsawDistrictCenters.containsKey(selected)
                      ? null
                      : _cityOverview,
                  minZoom: 9,
                  maxZoom: 16,
                  backgroundColor: mint,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onMapReady: () => _mapReady = true,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'pl.goodhood.app',
                    tileProvider: widget.tileProvider,
                    maxNativeZoom: 19,
                  ),
                  MarkerLayer(
                    markers: [
                      for (final district in warsawDistrictCenters.entries)
                        if (market.districts.contains(district.key))
                          Marker(
                            point: district.value,
                            width: 34,
                            height: 34,
                            child: _DistrictMarker(
                              name: district.key,
                              selected: district.key == selected,
                              hasCooks: activeDistricts.contains(district.key),
                              onPressed: () => _select(district.key),
                            ),
                          ),
                    ],
                  ),
                  SimpleAttributionLayer.singleLink(
                    text: '© OpenStreetMap contributors',
                    onTap: () => launchUrl(
                      Uri.https('www.openstreetmap.org', '/copyright'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            selected.isEmpty ? 'Cooks in Warsaw' : 'Cooks in $selected',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (districtCooks.isEmpty)
            const EmptyState(
              Icons.restaurant_outlined,
              'No active menus here yet',
              'Try another Warsaw district to find a cook.',
            ),
          for (final cook in districtCooks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: FoodPhoto(cook.coverImage),
                    ),
                  ),
                  title: Text(cook.profile['name'] as String),
                  subtitle: Text(
                    '${cook.profile['district']} · ${cook.dishCount} ${cook.dishCount == 1 ? 'dish' : 'dishes'}',
                  ),
                  trailing: cook.profile['id'] == market.profile?['id']
                      ? const Icon(Icons.chevron_right)
                      : IconButton(
                          tooltip: 'Message ${cook.profile['name']}',
                          icon: const Icon(Icons.chat_bubble_outline),
                          onPressed: () =>
                              widget.messageCook(context, cook.profile),
                        ),
                  onTap: () => widget.openMenu(context, cook.profile),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _DistrictMarker extends StatelessWidget {
  const _DistrictMarker({
    required this.name,
    required this.selected,
    required this.hasCooks,
    required this.onPressed,
  });

  final String name;
  final bool selected;
  final bool hasCooks;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: name,
    child: Semantics(
      selected: selected,
      child: Material(
        color: selected || hasCooks ? pine : Colors.white,
        elevation: selected ? 4 : 1,
        shape: const CircleBorder(
          side: BorderSide(color: Colors.white, width: 2),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Icon(
            selected ? Icons.location_on : Icons.location_on_outlined,
            color: selected || hasCooks ? Colors.white : pine,
            size: selected ? 27 : 21,
            semanticLabel: name,
          ),
        ),
      ),
    ),
  );
}
