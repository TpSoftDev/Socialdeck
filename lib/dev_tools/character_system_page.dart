/*----------------------- character_system_page.dart ------------------------*/
// Dev gallery for character poses.
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/profile/presentation/widgets/user_profile_face.dart';
import 'package:socialdeck/features/profile/providers/profile_data_provider.dart';

//------------------------------- CharacterSystemPage ----------------------//
class CharacterSystemPage extends StatelessWidget {
  const CharacterSystemPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SDeckTopNavigationBar(
              left: SDeckTopBarLeft.back,
              type: SDeckTopBarType.page,
              right: SDeckTopBarRight.none,
              title: 'Character System',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Wave Pose',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    const _PosePlate(child: SDeckWavePose()),
                    const SizedBox(height: 32),
                    const _SignedInWavePose(),
                    const SizedBox(height: 32),
                    Text(
                      'playerCard · Wave Right',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _PosePlate(
                      width: SDeckWaveRightPose.size,
                      height: SDeckWaveRightPose.size,
                      child: const SDeckWaveRightPose(image: UserProfileFace()),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

//------------------------------- Signed-in photo --------------------------//
class _SignedInWavePose extends ConsumerWidget {
  const _SignedInWavePose();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileDataProvider);

    return profile.when(
      loading: () => const _PosePlate(child: SDeckWavePose()),
      error: (_, _) => const _PosePlate(child: SDeckWavePose()),
      data: (data) {
        final url = data.photoUrl?.trim();
        final hasPhoto = url != null && url.isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasPhoto ? 'Wave Pose — ${data.username}' : 'Wave Pose with an image',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            const _PosePlate(
              child: SDeckWavePose(image: UserProfileFace()),
            ),
          ],
        );
      },
    );
  }
}

//------------------------------- Preview plate ----------------------------//
class _PosePlate extends StatelessWidget {
  final Widget child;
  final double width;
  final double height;

  const _PosePlate({
    required this.child,
    this.width = SDeckWavePose.width,
    this.height = SDeckWavePose.height,
  });

  // Figma's frame is about 100px. Three times that is large enough to judge.
  static const double _scale = 3;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SDeckBrandColors.warmOffWhite(Brightness.light),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: SizedBox(
            width: width * _scale,
            height: height * _scale,
            child: FittedBox(child: child),
          ),
        ),
      ),
    );
  }
}
