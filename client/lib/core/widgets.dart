import 'dart:convert';
// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'market_state.dart';

const pine = Color(0xff204e3a);
const paper = Color(0xfffaf9f5);
const mint = Color(0xffe6efe2);
const muted = Color(0xff576a5c);

class FoodPhoto extends StatelessWidget {
  const FoodPhoto(this.source, {super.key, this.fit = BoxFit.cover});
  final String source;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: mint,
      child: Center(
        child: Icon(
          Icons.restaurant_outlined,
          color: pine.withValues(alpha: .5),
        ),
      ),
    );
    if (source.isEmpty) return fallback;
    if (source.startsWith('data:image/')) {
      try {
        return Image.memory(
          base64Decode(source.split(',').last),
          fit: fit,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => fallback,
        );
      } on FormatException {
        return fallback;
      }
    }
    return Image.asset(
      'assets/$source.webp',
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class DistrictPicker extends StatelessWidget {
  const DistrictPicker(this.market, {super.key});
  final MarketState market;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: market.district,
    decoration: const InputDecoration(
      labelText: 'Warsaw district',
      prefixIcon: Icon(Icons.location_on_outlined),
    ),
    isExpanded: true,
    items: [
      const DropdownMenuItem(value: '', child: Text('All districts')),
      for (final district in market.districts)
        DropdownMenuItem(value: district, child: Text(district)),
    ],
    onChanged: (value) => market.setDistrict(value ?? ''),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(
    this.icon,
    this.title,
    this.message, {
    super.key,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: mint,
          foregroundColor: pine,
          child: Icon(icon),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center),
        if (action != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: action),
      ],
    ),
  );
}

void showFailure(BuildContext context, Object error) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(error.toString())));
}
