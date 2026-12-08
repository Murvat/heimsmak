// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/feature_navigation.dart';
import '../../core/market_state.dart';
import '../../core/widgets.dart';
import 'publish_post.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen(this.market, {super.key});
  final MarketState market;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late Future<List<JsonObject>> posts = widget.market.api.list('/feed');
  String kind = '';

  Future<void> refresh() async {
    final request = widget.market.api.list('/feed');
    setState(() => posts = request);
    try {
      await request;
    } catch (_) {
      /* FutureBuilder displays the error. */
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: posts,
    builder: (context, snapshot) {
      final filtered = (snapshot.data ?? []).where(
        (p) => kind.isEmpty || p['kind'] == kind,
      );
      return RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Neighborhood feed',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (widget.market.isCook)
                  IconButton.filledTonal(
                    tooltip: 'Share a post',
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      final published = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PublishPostScreen(widget.market.api),
                        ),
                      );
                      if (published == true && mounted) await refresh();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              children: [
                for (final item in ['', 'Food', 'Equipment'])
                  ChoiceChip(
                    label: Text(item.isEmpty ? 'All posts' : item),
                    selected: kind == item,
                    onSelected: (_) => setState(() => kind = item),
                  ),
              ],
            ),
            if (snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator()
            else if (snapshot.hasError)
              EmptyState(
                Icons.cloud_off,
                'Couldn’t load the feed',
                snapshot.error.toString(),
                action: OutlinedButton(
                  onPressed: refresh,
                  child: const Text('Try again'),
                ),
              )
            else if (filtered.isEmpty)
              const EmptyState(
                Icons.forum_outlined,
                'No posts yet',
                'New posts from Warsaw cooks will appear here.',
              )
            else
              for (final post in filtered)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: postCard(context, post),
                ),
          ],
        ),
      );
    },
  );

  Widget postCard(BuildContext context, JsonObject post) {
    final cook = post['cook'] as JsonObject;
    final image = post['image'] as String;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (image.isNotEmpty) SizedBox(height: 160, child: FoodPhoto(image)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LabelChip(
                  post['kind'] as String,
                  post['kind'] == 'Equipment'
                      ? Icons.handyman_outlined
                      : Icons.restaurant_outlined,
                ),
                const SizedBox(height: 7),
                Text(
                  post['title'] as String,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 5),
                Text(post['body'] as String),
                const SizedBox(height: 8),
                Text(
                  '${cook['name']} · ${cook['district']}',
                  style: const TextStyle(color: muted),
                ),
                if (cook['id'] != widget.market.profile?['id'])
                  TextButton.icon(
                    onPressed: () =>
                        FeatureNavigation.of(context).openChat(context, cook),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Message cook'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LabelChip extends StatelessWidget {
  const LabelChip(this.label, this.icon, {super.key});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: mint,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: pine),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: pine,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
