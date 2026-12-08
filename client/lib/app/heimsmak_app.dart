// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/feature_navigation.dart';
import '../core/market_state.dart';
import '../core/widgets.dart';
import '../features/account/account.dart';
import '../features/community/community.dart';
import '../features/marketplace/marketplace.dart';
import '../features/marketplace/publish_dish.dart';
import '../features/nearby/nearby_map.dart';
import '../features/messages/messages.dart';
import '../features/orders/orders.dart';

class HeimsmakApp extends StatefulWidget {
  const HeimsmakApp({super.key});

  @override
  State<HeimsmakApp> createState() => _HeimsmakAppState();
}

class _HeimsmakAppState extends State<HeimsmakApp> {
  final market = MarketState();
  late Future<void> startup = market.start();
  int tab = 0;

  @override
  void dispose() {
    market.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Heimsmak',
    builder: (context, navigator) => FeatureNavigation(
      signIn: (context) => requireProfile(context, market),
      openChat: _openChat,
      openCheckout: _openCheckout,
      child: navigator!,
    ),
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: pine, surface: paper),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: pine,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Color(0xffdce6da)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Color(0xffdce6da)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xffe6ebe2)),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: mint,
      ),
    ),
    home: FutureBuilder(
      future: startup,
      builder: (context, result) => ListenableBuilder(
        listenable: market,
        builder: (context, _) {
          final ready =
              result.connectionState == ConnectionState.done &&
              !result.hasError;
          return Scaffold(
            appBar: AppBar(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: pine,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.house_outlined,
                      color: Color(0xfff5ddaa),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 7),
                  const Text(
                    'heimsmak.',
                    style: TextStyle(
                      color: pine,
                      letterSpacing: -1.15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              actions: [
                if (ready)
                  IconButton(
                    tooltip: 'Account',
                    icon: const Icon(Icons.account_circle_outlined),
                    onPressed: () => openAccount(context),
                  ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: !ready
                  ? Center(
                      child: result.hasError
                          ? EmptyState(
                              Icons.cloud_off,
                              'Couldn’t connect to Heimsmak',
                              result.error.toString(),
                              action: FilledButton(
                                onPressed: () =>
                                    setState(() => startup = market.start()),
                                child: const Text('Retry'),
                              ),
                            )
                          : const CircularProgressIndicator(),
                    )
                  : KeyedSubtree(
                      key: ValueKey(market.profile?['id']),
                      child: IndexedStack(
                        index: tab,
                        children: [
                          DiscoverScreen(market),
                          if (tab == 1)
                            NearbyMapScreen(
                              market,
                              openMenu: (context, cook) => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CookMenu(market, cook),
                                ),
                              ),
                              messageCook: _openChat,
                            )
                          else
                            const SizedBox.shrink(),
                          if (tab == 2)
                            CommunityScreen(market)
                          else
                            const SizedBox.shrink(),
                          if (tab == 3)
                            InboxScreen(market)
                          else
                            const SizedBox.shrink(),
                          _SavedScreen(market),
                        ],
                      ),
                    ),
            ),
            bottomNavigationBar: ready
                ? NavigationBar(
                    selectedIndex: tab,
                    onDestinationSelected: (index) =>
                        setState(() => tab = index),
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.explore_outlined),
                        label: 'Discover',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.map_outlined),
                        label: 'Map',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.dynamic_feed_outlined),
                        label: 'Feed',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.chat_bubble_outline),
                        label: 'Chat',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.favorite_border),
                        label: 'Saved',
                      ),
                    ],
                  )
                : null,
          );
        },
      ),
    ),
  );

  Future<void> _openChat(BuildContext context, JsonObject partner) async {
    if (!await requireProfile(context, market) || !context.mounted) return;
    if (market.profile?['id'] == partner['id']) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(market, partner)),
    );
  }

  Future<void> _openCheckout(BuildContext context, JsonObject dish) async {
    if (!await requireProfile(context, market) || !context.mounted) return;
    final cook = dish['cook'] as JsonObject;
    if (market.profile?['id'] == cook['id']) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CheckoutScreen(market, dish)),
    );
  }

  Future<void> openAccount(BuildContext context) async {
    if (market.profile == null) {
      await requireProfile(context, market);
      return;
    }
    final profile = market.profile!;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(profile['name'] as String),
              subtitle: Text(
                '${market.isCook ? 'Cook' : 'Buyer'} · ${profile['district']}${profile['demo'] == true ? ' · Demo' : ''}',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.shopping_bag_outlined),
              title: const Text('Orders'),
              onTap: () => Navigator.pop(sheet, 'orders'),
            ),
            if (market.isCook)
              ListTile(
                leading: const Icon(Icons.restaurant_menu),
                title: const Text('List a dish'),
                onTap: () => Navigator.pop(sheet, 'dish'),
              ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () => Navigator.pop(sheet, 'logout'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (action == 'orders') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => OrdersScreen(market)),
      );
    } else if (action == 'dish') {
      final published = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => PublishDishScreen(market)),
      );
      if (published == true && context.mounted) {
        try {
          await market.refresh();
          if (mounted) setState(() => tab = 0);
        } catch (error) {
          if (context.mounted) showFailure(context, error);
        }
      }
    } else if (action == 'logout') {
      try {
        await market.signOut();
      } catch (error) {
        if (context.mounted) showFailure(context, error);
      }
    }
  }
}

class _SavedScreen extends StatelessWidget {
  const _SavedScreen(this.market);
  final MarketState market;

  @override
  Widget build(BuildContext context) {
    final saved = market.dishes.where((d) => market.saved.contains(d['id']));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Saved dishes', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (saved.isEmpty)
          const EmptyState(
            Icons.favorite_border,
            'Save your first dish',
            'Tap the heart on a dish to keep it here.',
          ),
        for (final dish in saved)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: DishTile(market, dish),
          ),
      ],
    );
  }
}
