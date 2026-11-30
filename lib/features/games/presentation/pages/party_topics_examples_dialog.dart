/*--------------------- party_topics_examples_dialog.dart --------------------*/
// Figma: Socialdeck - Party → Polished (v0.2) → Topics & Examples Edge Case
//   - Topics view:   node 6535:10013 (promptTopicsDialog)
//   - Examples view: node 6535:11359 (promptTopicsDialog)
//
// Built directly on SDeckDialog (showClose: false, showVisualPlaceholder: false)
// with SDeckChip sections for Topics and quoted Similar Prompts for Examples.
/*--------------------------------------------------------------------------*/

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';
import '../../domain/game_setup_state.dart';

class PartyTopicsExamplesDialog extends StatefulWidget {
  const PartyTopicsExamplesDialog({super.key, required this.draft});

  final GameSetupState draft;

  @override
  State<PartyTopicsExamplesDialog> createState() =>
      _PartyTopicsExamplesDialogState();
}

class _PartyTopicsExamplesDialogState extends State<PartyTopicsExamplesDialog> {
  static const List<SDeckChipColor> _groupChipColors = <SDeckChipColor>[
    SDeckChipColor.mintGreen,
    SDeckChipColor.lavender,
    SDeckChipColor.tangerine,
    SDeckChipColor.brightCoral,
    SDeckChipColor.skyBlue,
  ];

  static const List<SDeckChipColor> _topicChipColors = <SDeckChipColor>[
    SDeckChipColor.tangerine,
    SDeckChipColor.mintGreen,
    SDeckChipColor.lavender,
    SDeckChipColor.brightCoral,
    SDeckChipColor.skyBlue,
  ];

  bool _examples = false;

  Widget _buildChipSection(
    BuildContext context,
    String label,
    List<String> values,
    List<SDeckChipColor> palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.caption.copyWith(color: context.semantic.secondary),
        ),
        const SizedBox(height: SDeckSpace.gap8),
        Wrap(
          spacing: SDeckSpace.gap4,
          runSpacing: SDeckSpace.gap4,
          children: [
            for (int i = 0; i < values.length; i++)
              SDeckChip(label: values[i], color: palette[i % palette.length]),
          ],
        ),
      ],
    );
  }

  Widget _buildTopicsContent(
    BuildContext context,
    List<String> groups,
    List<String> topics,
    String style,
    String groupDescription,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildChipSection(context, "Who's playing?", groups, _groupChipColors),
        const SizedBox(height: SDeckSpace.gap16),
        _buildChipSection(context, 'What topics?', topics, _topicChipColors),
        const SizedBox(height: SDeckSpace.gap16),
        _buildChipSection(
          context,
          'How far to take?',
          <String>[style],
          const <SDeckChipColor>[SDeckChipColor.tangerine],
        ),
        if (groupDescription.isNotEmpty) ...[
          const SizedBox(height: SDeckSpace.gap16),
          Text(
            'About your group',
            style: Theme.of(
              context,
            ).textTheme.caption.copyWith(color: context.semantic.secondary),
          ),
          const SizedBox(height: SDeckSpace.gap8),
          Text(
            groupDescription,
            style: Theme.of(
              context,
            ).textTheme.footer.copyWith(color: context.semantic.primary),
          ),
        ],
      ],
    );
  }

  Widget _buildExamplesContent(BuildContext context, List<String> prompts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Similar Prompts',
          style: Theme.of(
            context,
          ).textTheme.caption.copyWith(color: context.semantic.secondary),
        ),
        const SizedBox(height: SDeckSpace.gap8),
        if (prompts.isEmpty)
          Text(
            'No examples approved yet.',
            style: Theme.of(
              context,
            ).textTheme.footer.copyWith(color: context.semantic.secondary),
          )
        else
          for (final String prompt in prompts)
            Text(
              '“$prompt”',
              style: Theme.of(
                context,
              ).textTheme.footer.copyWith(color: context.semantic.primary),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final GameSetupState draft = widget.draft;
    final List<String> groups =
        draft.groupCategories
            .expand((v) => v == 'Other' ? draft.customGroups : <String>[v])
            .toList();
    final List<String> topics =
        draft.selectedTopics
            .expand((v) => v == 'Other' ? draft.customTopics : <String>[v])
            .toList();
    final String style = switch (draft.styleLevel) {
      'light' => 'Chill (SFW)',
      'bold' => 'Normal',
      'wild' => 'Unhinged (NSFW)',
      _ => 'Not selected',
    };
    final String groupDescription = draft.groupDescription.trim();
    final List<String> prompts = draft.approvedExamples;
    final double dialogWidth =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.margin32;
    final double maxBodyHeight = math.min(
      360,
      MediaQuery.sizeOf(context).height * 0.48,
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
      child: SDeckDialog(
        key: const ValueKey('topics-examples-card'),
        title: _examples ? 'Examples' : 'Topics',
        showClose: false,
        showVisualPlaceholder: false,
        dialogWidth: dialogWidth,
        descriptionWidget: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxBodyHeight),
          child: SingleChildScrollView(
            key: ValueKey<bool>(_examples),
            child:
                _examples
                    ? _buildExamplesContent(context, prompts)
                    : _buildTopicsContent(
                      context,
                      groups,
                      topics,
                      style,
                      groupDescription,
                    ),
          ),
        ),
        secondaryAction: SDeckOutlineButton(
          key: const ValueKey('summary-toggle'),
          text: _examples ? 'Topics' : 'Examples',
          size: SDeckButtonSize.medium,
          onPressed: () => setState(() => _examples = !_examples),
        ),
        primaryAction: SDeckSolidButton(
          key: const ValueKey('summary-close'),
          text: 'Close',
          size: SDeckButtonSize.medium,
          onPressed: () => Navigator.pop(context),
        ),
      ),
    );
  }
}
