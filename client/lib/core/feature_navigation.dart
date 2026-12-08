// Keep compatibility with Flutter versions before Material moved packages.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'api_client.dart';

/// Navigation owned by the app shell and available to feature screens.
class FeatureNavigation extends InheritedWidget {
  const FeatureNavigation({
    super.key,
    required this.signIn,
    required this.openChat,
    required this.openCheckout,
    required super.child,
  });

  final Future<bool> Function(BuildContext) signIn;
  final Future<void> Function(BuildContext, JsonObject) openChat;
  final Future<void> Function(BuildContext, JsonObject) openCheckout;

  static FeatureNavigation of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FeatureNavigation>()!;

  @override
  bool updateShouldNotify(FeatureNavigation oldWidget) =>
      signIn != oldWidget.signIn ||
      openChat != oldWidget.openChat ||
      openCheckout != oldWidget.openCheckout;
}
