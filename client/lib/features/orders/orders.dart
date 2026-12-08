// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../core/api_client.dart';
import '../../core/feature_navigation.dart';
import '../../core/market_state.dart';
import '../../core/widgets.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(this.market, this.dish, {super.key});
  final MarketState market;
  final JsonObject dish;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  int quantity = 1;
  bool paying = false;
  String order = const Uuid().v4();

  Future<void> checkout() async {
    setState(() => paying = true);
    try {
      final result =
          await widget.market.api.request(
                '/checkout',
                body: {
                  'listing': widget.dish['id'],
                  'quantity': quantity,
                  'order': order,
                },
              )
              as JsonObject;
      final url = result['url'];
      if (url is String) {
        final uri = Uri.parse(url);
        if (uri.scheme != 'https' ||
            uri.host != 'checkout.stripe.com' ||
            uri.userInfo.isNotEmpty ||
            !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw StateError('Couldn’t open Stripe Checkout. Try again.');
        }
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => OrdersScreen(widget.market)),
      );
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  void adjust(int amount) {
    setState(() {
      quantity += amount;
      order = const Uuid().v4();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dish = widget.dish;
    final cook = dish['cook'] as JsonObject;
    final demo = widget.market.profile?['demo'] == true;
    final ready = demo ? dish['sample'] == true : dish['paymentsReady'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Review your order')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            dish['name'] as String,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Pickup in ${cook['district']}. Message ${cook['name']} to confirm a pickup time.',
          ),
          TextButton.icon(
            onPressed: paying
                ? null
                : () => FeatureNavigation.of(context).openChat(context, cook),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Message cook'),
          ),
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'Decrease quantity',
                onPressed: paying || quantity <= 1 ? null : () => adjust(-1),
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('$quantity'),
              ),
              IconButton.outlined(
                tooltip: 'Increase quantity',
                onPressed: paying || quantity >= 12 ? null : () => adjust(1),
                icon: const Icon(Icons.add),
              ),
              const Spacer(),
              Text(
                money(quantity * (dish['price'] as int)),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (demo || !ready)
            Text(
              demo
                  ? ready
                        ? 'Demo checkout. No money will be charged.'
                        : 'Demo checkout is available for sample dishes.'
                  : 'Online payments aren’t enabled for this cook.',
            ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: paying || !ready ? null : checkout,
            child: Text(
              paying
                  ? 'Opening checkout…'
                  : demo
                  ? 'Place demo order'
                  : 'Continue to Stripe Checkout',
            ),
          ),
        ],
      ),
    );
  }
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen(this.market, {super.key});
  final MarketState market;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with WidgetsBindingObserver {
  late Future<List<JsonObject>> orders = widget.market.api.list('/orders');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final request = widget.market.api.list('/orders');
    setState(() => orders = request);
    try {
      await request;
    } catch (_) {
      /* FutureBuilder displays the error. */
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Orders'),
      actions: [
        IconButton(
          tooltip: 'Refresh orders',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder(
      future: orders,
      builder: (context, snapshot) => RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator()
            else if (snapshot.hasError)
              EmptyState(
                Icons.cloud_off,
                'Couldn’t load orders',
                snapshot.error.toString(),
              )
            else if (snapshot.data!.isEmpty)
              const EmptyState(
                Icons.shopping_bag_outlined,
                'No orders yet',
                'Orders appear here after checkout.',
              )
            else
              for (final order in snapshot.data!)
                Card(
                  child: ListTile(
                    title: Text(order['dishName'] as String),
                    subtitle: Text(
                      '${order['quantity']} × ${money(order['unitPrice'] as int)} · ${orderLabel(order['status'] as String)}\nPickup in ${order['district']}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Message order partner',
                      icon: const Icon(Icons.chat_bubble_outline),
                      onPressed: () => FeatureNavigation.of(
                        context,
                      ).openChat(context, order['partner'] as JsonObject),
                    ),
                  ),
                ),
          ],
        ),
      ),
    ),
  );
}

String orderLabel(String value) => switch (value) {
  'demo_paid' => 'Demo order',
  'paid' => 'Paid',
  'pending' => 'Awaiting payment',
  'failed' => 'Payment incomplete',
  _ => value,
};
