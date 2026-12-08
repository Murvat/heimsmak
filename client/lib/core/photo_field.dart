import 'dart:convert';

import 'package:file_selector/file_selector.dart';
// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'widgets.dart';

class PhotoField extends StatefulWidget {
  const PhotoField({super.key, required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends State<PhotoField> {
  String? _imageName;
  bool _choosing = false;

  Future<void> _choose() async {
    setState(() => _choosing = true);
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Photos',
            extensions: ['jpg', 'jpeg', 'png', 'webp'],
            mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
            uniformTypeIdentifiers: [
              'public.jpeg',
              'public.png',
              'org.webmproject.webp',
            ],
          ),
        ],
      );
      if (file == null) return;
      if (await file.length() > 2000000) {
        throw StateError('Choose an image under 2 MB.');
      }
      final extension = file.name.split('.').last.toLowerCase();
      final type = extension == 'jpg' ? 'jpeg' : extension;
      if (!['jpeg', 'png', 'webp'].contains(type)) {
        throw StateError('Choose a JPEG, PNG or WebP.');
      }
      final encoded = base64Encode(await file.readAsBytes());
      if (!mounted || !widget.enabled) return;
      setState(() => _imageName = file.name);
      widget.onChanged('data:image/$type;base64,$encoded');
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: !widget.enabled || _choosing ? null : _choose,
    icon: const Icon(Icons.photo_outlined),
    label: Text(
      _imageName ?? 'Add photo (optional)',
      overflow: TextOverflow.ellipsis,
    ),
  );
}
