import 'dart:async';
// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/feature_navigation.dart';
import '../../core/market_state.dart';
import '../../core/widgets.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen(this.market, {super.key});
  final MarketState market;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  List<JsonObject>? threads;
  Object? error;
  Timer? timer;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.market.profile != null) {
      refresh();
      timer = Timer.periodic(const Duration(seconds: 6), (_) => refresh());
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (busy || widget.market.profile == null) return;
    busy = true;
    try {
      final latest = await widget.market.api.list('/inbox');
      if (mounted) {
        setState(() {
          threads = latest;
          error = null;
        });
      }
    } catch (issue) {
      if (mounted) setState(() => error = issue);
    } finally {
      busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    if (market.profile == null) {
      return EmptyState(
        Icons.chat_bubble_outline,
        'Start a conversation',
        'Sign in to ask a cook about a dish, pickup, or shared equipment.',
        action: FilledButton(
          onPressed: () => FeatureNavigation.of(context).signIn(context),
          child: const Text('Sign in'),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null)
            EmptyState(
              Icons.cloud_off,
              'Couldn’t load messages',
              error.toString(),
              action: OutlinedButton(
                onPressed: refresh,
                child: const Text('Try again'),
              ),
            )
          else if (threads == null)
            const LinearProgressIndicator()
          else if (threads!.isEmpty)
            const EmptyState(
              Icons.chat_bubble_outline,
              'No conversations yet',
              'Open a dish or community post to message a cook.',
            ),
          for (final thread in threads ?? <JsonObject>[])
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: mint,
                  foregroundColor: pine,
                  child: Icon(Icons.person_outline),
                ),
                title: Text(
                  (thread['partner'] as JsonObject)['name'] as String,
                ),
                subtitle: Text(
                  thread['body'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ChatScreen(market, thread['partner'] as JsonObject),
                    ),
                  );
                  if (mounted) await refresh();
                },
              ),
            ),
        ],
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen(this.market, this.partner, {super.key});
  final MarketState market;
  final JsonObject partner;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final compose = TextEditingController();
  final scroll = ScrollController();
  final List<JsonObject> messages = [];
  Timer? timer;
  bool fetching = false;
  bool sending = false;
  bool loaded = false;
  Object? error;

  String get endpoint =>
      '/messages/${Uri.encodeComponent(widget.partner['id'] as String)}';

  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    compose.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (fetching || !mounted) return;
    fetching = true;
    try {
      final after = messages.isEmpty ? '' : '?after=${messages.last['id']}';
      final response =
          await widget.market.api.request(endpoint + after) as JsonObject;
      final latest = (response['messages'] as List).cast<JsonObject>();
      if (!mounted) return;
      final nearEnd = !scroll.hasClients || scroll.position.extentBefore < 80;
      setState(() {
        messages.addAll(latest);
        loaded = true;
        error = null;
      });
      if (latest.isNotEmpty &&
          (nearEnd ||
              latest.last['senderId'] == widget.market.profile?['id'])) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scroll.hasClients) scroll.jumpTo(0);
        });
      }
    } catch (issue) {
      if (mounted) setState(() => error = issue);
    } finally {
      fetching = false;
    }
  }

  Future<void> send() async {
    final body = compose.text.trim();
    if (body.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await widget.market.api.request(endpoint, body: {'body': body});
      if (!mounted) return;
      if (compose.text.trim() == body) compose.clear();
      await refresh();
    } catch (issue) {
      if (mounted) showFailure(context, issue);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.partner['name'] as String)),
    body: SafeArea(
      child: Column(
        children: [
          if (error != null)
            MaterialBanner(
              content: Text(error.toString()),
              actions: [
                TextButton(onPressed: refresh, child: const Text('Retry')),
              ],
            ),
          if (!loaded && error == null) const LinearProgressIndicator(),
          Expanded(
            child: messages.isEmpty && loaded
                ? const EmptyState(
                    Icons.chat_bubble_outline,
                    'Say hello',
                    'Ask about the dish or arrange a pickup.',
                  )
                : ListView.builder(
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[messages.length - 1 - index];
                      final mine =
                          message['senderId'] == widget.market.profile?['id'];
                      return Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .76,
                          ),
                          margin: const EdgeInsets.only(bottom: 7),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: mine ? mint : Colors.white,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Text(message['body'] as String),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: compose,
                    maxLength: 1500,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      hintText: 'Write a message…',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send message',
                  onPressed: sending ? null : send,
                  icon: const Icon(Icons.send_outlined),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
