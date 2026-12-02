/*--------------------- party_topics_examples_dialog.dart --------------------*/
// Figma: Socialdeck - Party → Polished (v0.2) → Topics & Examples Edge Case
//   - Topics view:   node 6535:10013 (promptTopicsDialog)
//   - Examples view: node 6535:11359 (promptTopicsDialog)
//
// Built directly on SDeckDialog (showClose: false, showVisualPlaceholder: false)
// with SDeckChip sections for Topics and quoted Similar Prompts for Examples.
/*--------------------------------------------------------------------------*/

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
  int _exampleIndex = 0;
  final PageController _examplePages = PageController(keepPage: false);

  @override
  void dispose() {
    _examplePages.dispose();
    super.dispose();
  }

  void _moveExample(int index) {
    _examplePages.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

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
        _buildChipSection(
          context,
          'Game',
          [
            widget.draft.gameSelection == 'None' ||
                    widget.draft.gameSelection.trim().isEmpty
                ? 'Not selected'
                : widget.draft.gameSelection,
          ],
          const [SDeckChipColor.skyBlue],
        ),
        const SizedBox(height: SDeckSpace.gap16),
        _buildChipSection(
          context,
          'Rounds',
          [
            '${widget.draft.rounds} ${widget.draft.rounds == 1 ? 'round' : 'rounds'}',
          ],
          const [SDeckChipColor.lavender],
        ),
        const SizedBox(height: SDeckSpace.gap16),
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
        else ...[
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: context.semantic.surface,
              border: Border.all(
                color: context.component.carouselBorder,
                width: SDeckSize.size4,
              ),
              borderRadius: BorderRadius.circular(SDeckRadius.borderRadius16),
            ),
            clipBehavior: Clip.antiAlias,
            child: PageView.builder(
              key: const ValueKey('example-carousel'),
              controller: _examplePages,
              itemCount: prompts.length,
              onPageChanged: (index) => setState(() => _exampleIndex = index),
              itemBuilder:
                  (context, index) => Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(SDeckSpace.padding16),
                      child: Text(
                        '“${prompts[index]}”',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMediumFigma
                            .copyWith(color: context.semantic.primary),
                      ),
                    ),
                  ),
            ),
          ),
          const SizedBox(height: SDeckSpace.gap8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Previous example',
                color: context.semantic.primary,
                onPressed:
                    _exampleIndex > 0
                        ? () => _moveExample(_exampleIndex - 1)
                        : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SDeckPaginationIndicator(
                      totalSegments: prompts.length,
                      currentIndex: _exampleIndex,
                    ),
                    const SizedBox(height: SDeckSpace.gap4),
                    Text(
                      '${_exampleIndex + 1} of ${prompts.length}',
                      style: Theme.of(context).textTheme.caption.copyWith(
                        color: context.semantic.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Next example',
                color: context.semantic.primary,
                onPressed:
                    _exampleIndex < prompts.length - 1
                        ? () => _moveExample(_exampleIndex + 1)
                        : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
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
      'wild' => 'Unhinged',
      _ => 'Not selected',
    };
    final String groupDescription = draft.groupDescription.trim();
    final List<String> prompts = draft.approvedExamples;
    final double dialogWidth =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.margin32;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
      child: SingleChildScrollView(
        child: SDeckDialog(
          key: const ValueKey('topics-examples-card'),
          title: _examples ? 'Examples' : 'Topics',
          showClose: false,
          showVisualPlaceholder: false,
          dialogWidth: dialogWidth,
          descriptionWidget:
              _examples
                  ? _buildExamplesContent(context, prompts)
                  : _buildTopicsContent(
                    context,
                    groups,
                    topics,
                    style,
                    groupDescription,
                  ),
          secondaryAction: SDeckOutlineButton(
            key: const ValueKey('summary-toggle'),
            fullWidth: true,
            text: _examples ? 'Topics' : 'Examples',
            size: SDeckButtonSize.medium,
            onPressed:
                () => setState(() {
                  _examples = !_examples;
                  _exampleIndex = 0;
                  if (_examplePages.hasClients) _examplePages.jumpToPage(0);
                }),
          ),
          primaryAction: SDeckSolidButton(
            key: const ValueKey('summary-close'),
            fullWidth: true,
            text: 'Close',
            size: SDeckButtonSize.medium,
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }
}
