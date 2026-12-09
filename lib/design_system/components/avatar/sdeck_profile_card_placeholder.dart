/*------------------- sdeck_profile_card_placeholder.dart -------------------*/
// Figma profileCard / profileCardPlaceholder — shows a user's saved profile
// image with Firestore transform data, or the checkered placeholder when empty.
//
// Two variants:
//   fixed      — explicit pixel size, rounded-square corners. Use in tight
//                layouts like the top bar or list rows.
//   responsive — fills the parent width, always a perfect circle. Use inside
//                grids or any scaling container.
//
// Usage:
//   SDeckProfileCardPlaceholder()
//   SDeckProfileCardPlaceholder(variant: SDeckProfileCardVariant.responsive)
//   SDeckProfileCardPlaceholder(
//     photoUrl: user.photoUrl,
//     scale: user.scale,
//     panX: user.panX,
//     panY: user.panY,
//     rotation: user.rotation,
//     variant: SDeckProfileCardVariant.fixed,
//     size: 48,
//   )
//   SDeckProfileCardPlaceholder(signedInUser: true)
//   SDeckProfileCardPlaceholder(userId: member.uid, variant: responsive)
//
// userId and signedInUser read the provider layer. They do not query
// Firestore themselves. A missing photo still draws the checker.
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/features/profile/domain/profile_data_state.dart';
import 'package:socialdeck/features/profile/providers/profile_data_provider.dart';
import '../../tokens/index.dart';
import '../placeholders/sdeck_visual_placeholder.dart';
import 'profile_card_enums.dart';

//====================== SDeckProfileCardPlaceholder =========================//
class SDeckProfileCardPlaceholder extends StatelessWidget {
  //------------------------------- Properties --------------------------------//

  // Viewport used when profile transforms are saved (edit photo flow).
  static const double _transformReferenceSize = 370.0;

  final SDeckProfileCardVariant variant;

  // Only applies to the fixed variant. The responsive variant ignores this
  // and fills its parent instead.
  final double size;

  // Firebase Storage URL. When null or empty, shows the checkered placeholder.
  final String? photoUrl;

  // Saved profile adjustment values from Firestore users doc.
  final double scale;
  final double panX;
  final double panY;
  final double rotation;

  /// Another player's id. Watches userProfileProvider for that document.
  final String? userId;

  /// Signed-in user. Watches profileDataProvider. Ignored when [userId] is set.
  final bool signedInUser;

  //------------------------------- Constructor -------------------------------//
  const SDeckProfileCardPlaceholder({
    super.key,
    this.variant = SDeckProfileCardVariant.fixed,
    this.size = 48,
    this.photoUrl,
    this.scale = 1.0,
    this.panX = 0.0,
    this.panY = 0.0,
    this.rotation = 0.0,
    this.userId,
    this.signedInUser = false,
  });

  //*************************** Build Method **********************************//
  @override
  Widget build(BuildContext context) {
    if (userId != null || signedInUser) {
      return _ProfileCardFromProvider(
        userId: userId,
        signedInUser: signedInUser && userId == null,
        variant: variant,
        size: size,
      );
    }
    return switch (variant) {
      SDeckProfileCardVariant.fixed => _buildFixed(),
      SDeckProfileCardVariant.responsive => _buildResponsive(),
    };
  }

  //*************************** Variants **************************************//

  Widget _buildFixed() {
    return _buildFramedContent(
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(SDeckRadius.borderRadius24),
    );
  }

  Widget _buildResponsive() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(SDeckRadius.borderRadius999),
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final dimension = constraints.maxWidth;
            return _buildContent(width: dimension, height: dimension);
          },
        ),
      ),
    );
  }

  Widget _buildFramedContent({
    required double width,
    required double height,
    required BorderRadius borderRadius,
  }) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: _buildContent(width: width, height: height),
      ),
    );
  }

  Widget _buildContent({required double width, required double height}) {
    final trimmedUrl = photoUrl?.trim();
    final hasPhoto = trimmedUrl != null && trimmedUrl.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        const SDeckVisualPlaceholder(borderRadius: BorderRadius.zero),
        if (hasPhoto)
          _buildTransformedImage(url: trimmedUrl, width: width, height: height),
      ],
    );
  }

  Widget _buildTransformedImage({
    required String url,
    required double width,
    required double height,
  }) {
    final scaledPanX = panX * (width / _transformReferenceSize);
    final scaledPanY = panY * (height / _transformReferenceSize);

    return ClipRect(
      child: Transform(
        alignment: Alignment.center,
        transform:
            Matrix4.identity()
              ..translate(scaledPanX, scaledPanY)
              ..rotateZ(rotation)
              ..scale(scale),
        child: Image.network(
          url,
          fit: BoxFit.cover,
          width: width,
          height: height,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

//------------------------------- Provider read -----------------------------//
/// Loads one user document through the profile providers, then paints the
/// same card with no user id so the draw path stays the checker fallback.
class _ProfileCardFromProvider extends ConsumerWidget {
  const _ProfileCardFromProvider({
    required this.userId,
    required this.signedInUser,
    required this.variant,
    required this.size,
  });

  final String? userId;
  final bool signedInUser;
  final SDeckProfileCardVariant variant;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (signedInUser) {
      final AsyncValue<ProfileDataState> profile = ref.watch(profileDataProvider);
      return profile.when(
        data: _card,
        loading: () => _card(null),
        error: (_, _) => _card(null),
      );
    }
    final AsyncValue<ProfileDataState?> profile = ref.watch(
      userProfileProvider(userId!),
    );
    return profile.when(
      data: _card,
      loading: () => _card(null),
      error: (_, _) => _card(null),
    );
  }

  Widget _card(ProfileDataState? data) {
    return SDeckProfileCardPlaceholder(
      variant: variant,
      size: size,
      photoUrl: data?.photoUrl,
      scale: data?.scale ?? 1,
      panX: data?.panX ?? 0,
      panY: data?.panY ?? 0,
      rotation: data?.rotation ?? 0,
    );
  }
}
