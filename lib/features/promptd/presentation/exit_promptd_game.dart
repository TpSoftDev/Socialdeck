import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Gameplay is pushed on the root Navigator, outside GoRouter's page list.
/// Remove that route even when GoRouter already considers Home current.
void exitPromptdGame(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  if (router != null) {
    navigator.popUntil((route) => route.isFirst);
    router.go('/home');
  } else {
    navigator.maybePop();
  }
}
