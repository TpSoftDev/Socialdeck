/*------------------------ user_profile_face.dart -------------------------*/
// Cropped profile photo for a character pose. This is not the circular
// profile card. A missing photo keeps the warm empty face the pose uses.
//
//   const UserProfileFace()
//   UserProfileFace(uid: member.uid)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';

import '../../domain/profile_data_state.dart';
import '../../providers/profile_data_provider.dart';

//------------------------------- UserProfileFace --------------------------//
class UserProfileFace extends ConsumerWidget {
  const UserProfileFace({super.key, this.uid});

  /// Null reads the signed-in user. A value reads that player's document.
  final String? uid;

  // Saved pan is in the adjustment-card image area.
  static const double _adjustWidth = 160;
  static const double _adjustHeight = 256;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? id = uid ?? ref.watch(currentUserProvider)?.uid;
    if (id == null) return const _EmptyFace();

    final profile = ref.watch(userProfileProvider(id));
    return profile.when(
      data: (data) => _face(data),
      loading: () => const _EmptyFace(),
      error: (_, _) => const _EmptyFace(),
    );
  }

  Widget _face(ProfileDataState? profile) {
    final String? url = profile?.photoUrl?.trim();
    if (profile == null || url == null || url.isEmpty) {
      return const _EmptyFace();
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 46.154;
        final double height =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 64.616;
        final Matrix4 matrix =
            Matrix4.identity()
              ..translateByDouble(
                profile.panX * (width / _adjustWidth),
                profile.panY * (height / _adjustHeight),
                0,
                1,
              )
              ..rotateZ(profile.rotation)
              ..scaleByDouble(profile.scale, profile.scale, 1, 1);

        return ClipRect(
          child: Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              width: width,
              height: height,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const _EmptyFace(),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyFace extends StatelessWidget {
  const _EmptyFace();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SDeckBrandColors.warmOffWhite(Theme.of(context).brightness),
    );
  }
}
