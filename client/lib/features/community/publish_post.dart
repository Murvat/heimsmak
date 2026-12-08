// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/photo_field.dart';
import '../../core/widgets.dart';

class PublishPostScreen extends StatefulWidget {
  const PublishPostScreen(this.api, {super.key});
  final ApiClient api;

  @override
  State<PublishPostScreen> createState() => _PublishPostScreenState();
}

class _PublishPostScreenState extends State<PublishPostScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _kind = 'Food';
  bool _busy = false;
  String? _image;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await widget.api.request(
        '/feed',
        body: {
          'title': _title.text,
          'body': _body.text,
          'kind': _kind,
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
    appBar: AppBar(title: const Text('Share a post')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TextFormField(
            controller: _title,
            enabled: !_busy,
            maxLength: 90,
            validator: _requiredText,
            decoration: const InputDecoration(labelText: 'Post title'),
          ),
          DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'Post type'),
            items: const [
              DropdownMenuItem(value: 'Food', child: Text('Food')),
              DropdownMenuItem(value: 'Equipment', child: Text('Equipment')),
            ],
            onChanged: _busy ? null : (value) => _kind = value ?? _kind,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _body,
            enabled: !_busy,
            validator: _requiredText,
            maxLength: 1200,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Details'),
          ),
          PhotoField(enabled: !_busy, onChanged: (image) => _image = image),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _publish,
            child: Text(_busy ? 'Publishing…' : 'Publish post'),
          ),
        ],
      ),
    ),
  );
}
