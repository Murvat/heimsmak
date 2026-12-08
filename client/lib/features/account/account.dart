// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/market_state.dart';

Future<bool> requireProfile(BuildContext context, MarketState market) async {
  if (market.profile != null) return true;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => SignInScreen(market)),
  );
  return market.profile != null;
}

class SignInScreen extends StatefulWidget {
  const SignInScreen(this.market, {super.key});
  final MarketState market;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final name = TextEditingController();
  String role = 'buyer';
  String? district;
  bool onboarding = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    district = widget.market.district.isEmpty ? null : widget.market.district;
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (issue) {
      if (mounted) setState(() => error = issue.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finish() async {
    await widget.market.refresh();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    return Scaffold(
      appBar: AppBar(
        title: Text(onboarding ? 'Your Heimsmak profile' : 'Sign in'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            onboarding ? 'Make yourself at home' : 'Welcome to Heimsmak',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            onboarding
                ? 'Choose how you’ll use Heimsmak and where you’re based.'
                : 'Sign in to order food, message a cook or start sharing from your kitchen.',
          ),
          const SizedBox(height: 20),
          if (onboarding) ...[
            TextField(
              controller: name,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Your name'),
            ),
            roleField(),
            const SizedBox(height: 12),
            districtField(),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      if (name.text.trim().isEmpty || district == null) {
                        throw StateError(
                          'Enter your name and choose a district.',
                        );
                      }
                      market.profile =
                          await market.api.request(
                                '/me',
                                body: {
                                  'name': name.text.trim(),
                                  'district': district,
                                  'role': role,
                                },
                              )
                              as JsonObject;
                      await finish();
                    }),
              child: const Text('Save profile'),
            ),
          ] else ...[
            if (market.session.configured)
              FilledButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await market.session.signIn();
                        await market.loadProfile();
                        if (market.profile != null) {
                          await finish();
                        } else if (mounted) {
                          setState(() => onboarding = true);
                        }
                      }),
                child: const Text('Continue to sign in'),
              ),
            if (!market.session.configured && !market.demoEnabled)
              const Text('Sign-in is unavailable in this build.'),
            if (market.demoEnabled) ...[
              const SizedBox(height: 14),
              Text(
                'Try a demo account',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              districtField(),
              const SizedBox(height: 12),
              for (final demoRole in ['buyer', 'cook'])
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final session =
                              await market.api.request(
                                    '/demo',
                                    auth: false,
                                    body: {
                                      'role': demoRole,
                                      'district':
                                          district ?? market.districts.first,
                                    },
                                  )
                                  as JsonObject;
                          await market.session.enterDemo(
                            session['token'] as String,
                          );
                          market.profile = session['user'] as JsonObject;
                          await finish();
                        }),
                  child: Text('Demo $demoRole'),
                ),
            ],
          ],
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Widget districtField() => DropdownButtonFormField<String>(
    initialValue: district,
    decoration: const InputDecoration(labelText: 'Warsaw district'),
    items: [
      for (final item in widget.market.districts)
        DropdownMenuItem(value: item, child: Text(item)),
    ],
    onChanged: busy ? null : (value) => setState(() => district = value),
  );

  Widget roleField() => DropdownButtonFormField<String>(
    initialValue: role,
    decoration: const InputDecoration(labelText: 'Account type'),
    items: const [
      DropdownMenuItem(value: 'buyer', child: Text('Buyer')),
      DropdownMenuItem(value: 'cook', child: Text('Cook')),
    ],
    onChanged: busy ? null : (value) => setState(() => role = value ?? 'buyer'),
  );
}
