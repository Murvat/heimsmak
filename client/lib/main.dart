// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app/heimsmak_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HeimsmakApp());
}
