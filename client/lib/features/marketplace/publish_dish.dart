// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/market_state.dart';
import '../../core/photo_field.dart';
import '../../core/widgets.dart';

class PublishDishScreen extends StatefulWidget {
  const PublishDishScreen(this.market, {super.key});
  final MarketState market;

  @override
  State<PublishDishScreen> createState() => _PublishDishScreenState();
}

class _PublishDishScreenState extends State<PublishDishScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _allergens = TextEditingController();
  final _price = TextEditingController();
  late String? _category = widget.market.categories.firstOrNull;
  bool _busy = false;
  String? _image;

  @override
  void dispose() {
    for (final field in [_name, _description, _allergens, _price]) {
      field.dispose();
    }
    super.dispose();
  }

  int? get _priceInGrosz {
    final value = _price.text.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,5}(\.\d{1,2})?$').hasMatch(value)) return null;
    final result = (double.parse(value) * 100).round();
    return result >= 100 && result <= 1000000 ? result : null;
  }

  Future<void> _publish() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await widget.market.api.request(
        '/listings',
        body: {
          'name': _name.text,
          'description': _description.text,
          'category': _category,
          'price': _priceInGrosz,
          'allergens': _allergens.text,
          'image': _image,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _requiredText(String? value) =>
      (value ?? '').trim().isEmpty ? 'This field is required.' : null;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('List a dish')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TextFormField(
            controller: _name,
            enabled: !_busy,
            maxLength: 90,
            validator: _requiredText,
            decoration: const InputDecoration(labelText: 'Dish name'),
          ),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            validator: _requiredText,
            items: [
              for (final category in widget.market.categories)
                DropdownMenuItem(value: category, child: Text(category)),
            ],
            onChanged: _busy ? null : (value) => _category = value,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _price,
            enabled: !_busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Price per portion (PLN)',
            ),
            validator: (_) => _priceInGrosz == null
                ? 'Enter a price between 1 and 10,000 zł.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            enabled: !_busy,
            validator: _requiredText,
            maxLength: 1000,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          TextFormField(
            controller: _allergens,
            enabled: !_busy,
            validator: _requiredText,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Allergen information',
            ),
          ),
          PhotoField(enabled: !_busy, onChanged: (image) => _image = image),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _publish,
            child: Text(_busy ? 'Publishing…' : 'Publish dish'),
          ),
        ],
      ),
    ),
  );
}
