// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/feature_navigation.dart';
import '../../core/market_state.dart';
import '../../core/widgets.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen(this.market, {super.key});
  final MarketState market;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String category = '';
  String query = '';
  String sort = 'recommended';
  bool cooks = false;

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    final listings = market.dishes.where((d) {
      final cook = d['cook'] as JsonObject;
      return (market.district.isEmpty || cook['district'] == market.district) &&
          (cooks || category.isEmpty || d['category'] == category) &&
          (query.isEmpty ||
              [
                d['name'],
                d['description'],
                cook['name'],
              ].any((value) => value.toString().toLowerCase().contains(query)));
    }).toList();
    if (sort == 'low') {
      listings.sort((a, b) => (a['price'] as int).compareTo(b['price'] as int));
    }
    if (sort == 'high') {
      listings.sort((a, b) => (b['price'] as int).compareTo(a['price'] as int));
    }
    final groupedCooks = <String, List<JsonObject>>{};
    if (cooks) {
      for (final dish in listings) {
        groupedCooks
            .putIfAbsent((dish['cook'] as JsonObject)['id'] as String, () => [])
            .add(dish);
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
        try {
          await market.refresh();
        } catch (error) {
          if (context.mounted) showFailure(context, error);
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 8, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Hero(),
                  const SizedBox(height: 15),
                  DistrictPicker(market, key: ValueKey(market.district)),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (value) =>
                        setState(() => query = value.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      hintText: 'Search dishes or cooks',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.restaurant_outlined),
                        label: Text('Dishes'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.people_outline),
                        label: Text('Local cooks'),
                      ),
                    ],
                    selected: {cooks},
                    showSelectedIcon: false,
                    onSelectionChanged: (values) =>
                        setState(() => cooks = values.first),
                  ),
                  if (!cooks) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 47,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final item in ['', ...market.categories])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(item.isEmpty ? 'All dishes' : item),
                                selected: category == item,
                                onSelected: (_) =>
                                    setState(() => category = item),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          cooks ? 'Local cooks' : 'Dishes near you',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (!cooks)
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.sort),
                          tooltip: 'Sort dishes',
                          onSelected: (value) => setState(() => sort = value),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'recommended',
                              child: Text('Recommended'),
                            ),
                            PopupMenuItem(
                              value: 'low',
                              child: Text('Price: low to high'),
                            ),
                            PopupMenuItem(
                              value: 'high',
                              child: Text('Price: high to low'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (listings.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyState(
                Icons.search_off,
                'Nothing found',
                'Try another Warsaw district, category, or search term.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
              sliver: SliverList.separated(
                itemCount: cooks ? groupedCooks.length : listings.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (!cooks) return DishTile(market, listings[index]);
                  final menu = groupedCooks.values.elementAt(index);
                  final cook = menu.first['cook'] as JsonObject;
                  return Card(
                    child: ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: SizedBox(
                          width: 62,
                          height: 52,
                          child: FoodPhoto(menu.first['image'] as String),
                        ),
                      ),
                      title: Text(cook['name'] as String),
                      subtitle: Text(
                        '${cook['district']} • ${menu.length} ${menu.length == 1 ? 'dish' : 'dishes'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CookMenu(market, cook),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: SizedBox(
      height: 176,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const FoodPhoto('hero'),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xffe6efe2),
                  Color(0xf2e6efe2),
                  Color(0x20e6efe2),
                ],
                stops: [0, .35, 1],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 88,
            top: 21,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'WARSAW, POLAND',
                  style: TextStyle(
                    color: pine,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Homemade food.\nCloser to home.',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: pine,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.2,
                    height: 1.07,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class DishTile extends StatelessWidget {
  const DishTile(this.market, this.dish, {super.key});
  final MarketState market;
  final JsonObject dish;

  @override
  Widget build(BuildContext context) {
    final cook = dish['cook'] as JsonObject;
    final id = dish['id'] as String;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => DishDetails(market, dish)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  width: 81,
                  height: 74,
                  child: FoodPhoto(dish['image'] as String),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dish['name'] as String,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${cook['name']} · ${cook['district']}',
                      style: const TextStyle(fontSize: 12, color: muted),
                    ),
                    Text(
                      money(dish['price'] as int),
                      style: const TextStyle(
                        color: pine,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              ListenableBuilder(
                listenable: market,
                builder: (context, _) => IconButton(
                  tooltip: market.saved.contains(id)
                      ? 'Remove from saved'
                      : 'Save dish',
                  icon: Icon(
                    market.saved.contains(id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: pine,
                  ),
                  onPressed: () => market.toggleSave(id),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CookMenu extends StatelessWidget {
  const CookMenu(this.market, this.cook, {super.key});
  final MarketState market;
  final JsonObject cook;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(cook['name'] as String)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pickup in ${cook['district']}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (cook['id'] != market.profile?['id'])
                TextButton.icon(
                  onPressed: () =>
                      FeatureNavigation.of(context).openChat(context, cook),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Message cook'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Menu', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final item in market.dishes.where(
          (d) => (d['cook'] as JsonObject)['id'] == cook['id'],
        ))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DishTile(market, item),
          ),
      ],
    ),
  );
}

class DishDetails extends StatelessWidget {
  const DishDetails(this.market, this.dish, {super.key, this.showMenu = true});
  final MarketState market;
  final JsonObject dish;
  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    final cook = dish['cook'] as JsonObject;
    return Scaffold(
      appBar: AppBar(title: const Text('Dish details')),
      body: ListenableBuilder(
        listenable: market,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 218,
                child: FoodPhoto(dish['image'] as String),
              ),
            ),
            const SizedBox(height: 15),
            Text(
              'Pickup in ${cook['district']}',
              style: const TextStyle(color: muted),
            ),
            Text(
              dish['name'] as String,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(dish['description'] as String),
            if (showMenu)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => CookMenu(market, cook)),
                  ),
                  icon: const Icon(Icons.restaurant_menu),
                  label: Text('${cook['name']} · View menu'),
                ),
              ),
            const SizedBox(height: 8),
            Text('Allergens: ${dish['allergens']}'),
            const SizedBox(height: 12),
            Text(
              '${money(dish['price'] as int)} per portion',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            if (cook['id'] != market.profile?['id']) ...[
              FilledButton.icon(
                icon: const Icon(Icons.shopping_bag_outlined),
                label: const Text('Order for pickup'),
                onPressed: () =>
                    FeatureNavigation.of(context).openCheckout(context, dish),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Message cook'),
                onPressed: () =>
                    FeatureNavigation.of(context).openChat(context, cook),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
