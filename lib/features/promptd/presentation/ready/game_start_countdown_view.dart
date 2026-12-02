import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';

/// Presentation only. The caller supplies the shared countdown later.
class GameStartCountdownView extends StatelessWidget {
  const GameStartCountdownView({super.key, required this.seconds});
  final int seconds;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.semantic.surface,
    child: Center(
      child: Semantics(
        liveRegion: true,
        label: 'Game starts in $seconds',
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Get ready!',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              Text(
                '$seconds',
                key: const ValueKey('start-countdown'),
                style: Theme.of(context).textTheme.displayLarge,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
