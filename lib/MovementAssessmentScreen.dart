import 'package:flutter/material.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

import 'WorkoutResultScreen.dart';
import 'demo_event_log.dart';
import 'demo_settings.dart';
import 'movement_assessment.dart';

/// Runs the movement assessment and shows a scored card per exercise,
/// with the per-rep / per-second timeline from intervalInsights.
class MovementAssessmentScreen extends StatefulWidget {
  final SmkitUiFlutterPlugin plugin;
  final DemoSettings settings;

  /// Shared event handling; the summary is shown here.
  final void Function(SMKitStatus) onHandle;

  const MovementAssessmentScreen({
    super.key,
    required this.plugin,
    required this.settings,
    required this.onHandle,
  });

  @override
  State<MovementAssessmentScreen> createState() =>
      _MovementAssessmentScreenState();
}

class _MovementAssessmentScreenState extends State<MovementAssessmentScreen> {
  MovementAssessmentSummary? _summary;
  Object? _raw;
  bool _starting = false;

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await widget.settings.applyTo(widget.plugin);
      await widget.plugin.startCustomizedAssessment(
        assessment: movementAssessmentWorkout(),
        modifications: widget.settings.modifications,
        onHandle: _onStatus,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start the assessment: $error')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _onStatus(SMKitStatus status) {
    widget.onHandle(status);
    final data = status.data;
    if (data is! SMKitAssessmentSummaryData && data is! SMCustomWorkoutData) {
      return;
    }
    final summary = MovementAssessmentSummary.fromSummary(data!);
    DemoEventLog.instance.add('Movement assessment', {
      for (final card in summary.cards)
        card.move.detector: card.finalScore ?? card.reps ?? 'not performed',
    });
    if (mounted) {
      setState(() {
        _summary = summary;
        _raw = data;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: const Text('Movement Assessment')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (summary == null)
            _intro()
          else ...[
            Text(
              'Movement Assessment',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (summary.totalTime != null)
              Text('${(summary.totalTime! / 60).toStringAsFixed(1)} min'),
            const SizedBox(height: 8),
            for (final card in summary.cards) _MovementCardView(card: card),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _starting ? null : _start,
            child: Text(summary == null ? 'Start assessment' : 'Start again'),
          ),
          if (_raw != null)
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WorkoutResultScreen(workoutResult: _raw!),
                ),
              ),
              child: const Text('Show the full summary'),
            ),
        ],
      ),
    );
  }

  Widget _intro() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Six 20-second functional moves, each with its own score, '
        'then $highKneesSeconds seconds of high knees counted in reps.',
      ),
      const SizedBox(height: 8),
      for (final move in movementMoves)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(move.title),
          subtitle: Text(switch (move.kind) {
            MovementCardKind.sideBend => 'Final score from the side-bend score',
            MovementCardKind.hold => 'Final score = peak ROM × in-position technique',
            MovementCardKind.reps => 'Reps done',
          }),
        ),
    ],
  );
}

Color _bandColor(double value) => switch (bandOf(value)) {
  ScoreBand.low => Colors.red,
  ScoreBand.moderate => Colors.amber,
  ScoreBand.excellent => Colors.green,
};

class _MovementCardView extends StatelessWidget {
  final MovementCard card;

  const _MovementCardView({required this.card});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isReps = card.move.kind == MovementCardKind.reps;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 6,
              color: !card.measured
                  ? theme.disabledColor
                  : isReps
                  ? theme.colorScheme.primary
                  : _bandColor(card.bandValue),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(card.move.title, style: theme.textTheme.titleMedium),
                    if (!card.measured)
                      const Text('Not performed')
                    else ...[
                      Text(isReps ? 'Reps done' : 'Final score'),
                      Text(
                        isReps ? '${card.reps}' : '${card.finalScore}%',
                        style: theme.textTheme.displaySmall,
                      ),
                      for (final metric in card.metrics)
                        _MetricRow(metric: metric),
                      if (card.slowFromRep != null)
                        Text('Even pace until rep ${card.slowFromRep}, then slowing.'),
                      if (card.timeline.isNotEmpty)
                        _Timeline(entries: card.timeline),
                    ],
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

class _MetricRow extends StatelessWidget {
  final MovementMetric metric;

  const _MetricRow({required this.metric});

  @override
  Widget build(BuildContext context) {
    final value = metric.value;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(metric.title)),
              Opacity(
                opacity: metric.display == 'Not measured' ? 0.5 : 1,
                child: Text(metric.display),
              ),
            ],
          ),
          if (value != null) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: value,
              minHeight: 6,
              color: _bandColor(value),
            ),
          ],
        ],
      ),
    );
  }
}

/// One bar per rep or hold second: clean filled, corrected dark,
/// out of position outlined, no tracking faint. Tap a bar for its details.
class _Timeline extends StatefulWidget {
  final List<TimelineEntry> entries;

  const _Timeline({required this.entries});

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entries = widget.entries;
    final isHold = entries.first.row.kind == 'holdSecond';
    final bpms = entries.map((e) => e.row.bpm).whereType<int>();
    final peakBpm = bpms.isEmpty ? null : bpms.reduce((a, b) => a > b ? a : b);
    final counts = <IntervalMark, int>{};
    for (final entry in entries) {
      counts[entry.mark] = (counts[entry.mark] ?? 0) + 1;
    }
    final selected = _selected == null ? null : entries[_selected!];

    Color fill(IntervalMark mark) => switch (mark) {
      IntervalMark.clean => scheme.primary,
      IntervalMark.corrected => scheme.onSurface,
      IntervalMark.outOfPosition => Colors.transparent,
      IntervalMark.untracked => Colors.transparent,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          isHold ? 'Hold timeline · seconds' : 'Rep timeline',
          style: theme.textTheme.labelLarge,
        ),
        Text(
          [
            if (counts[IntervalMark.clean] != null)
              '${counts[IntervalMark.clean]} ${isHold ? 'clean hold' : 'clean'}',
            if (counts[IntervalMark.corrected] != null)
              '${counts[IntervalMark.corrected]} corrected',
            if (counts[IntervalMark.outOfPosition] != null)
              '${counts[IntervalMark.outOfPosition]} out of position',
            if (counts[IntervalMark.untracked] != null)
              '${counts[IntervalMark.untracked]} no tracking',
          ].join(' · '),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < entries.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _selected = _selected == i ? null : i),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Column(
                      children: [
                        Container(
                          width: 14,
                          height: entries[i].row.bpm != null && peakBpm != null
                              ? 44 * entries[i].row.bpm! / peakBpm
                              : 28,
                          decoration: BoxDecoration(
                            color: isHold && entries[i].mark == IntervalMark.clean
                                ? fill(entries[i].mark).withValues(
                                    alpha: 0.35 + 0.65 * entries[i].fill,
                                  )
                                : fill(entries[i].mark),
                            border: Border.all(
                              color: entries[i].mark == IntervalMark.untracked
                                  ? theme.disabledColor
                                  : _selected == i
                                  ? scheme.secondary
                                  : scheme.outline,
                              width: _selected == i ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        Text(
                          '${entries[i].row.index}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${selected.title}: ${selected.description}'
              '${selected.row.bpm == null ? '' : ' · ${selected.row.bpm} bpm'}'
              '${isHold && selected.row.inPositionMs != null ? ' · ${(selected.row.inPositionMs! / 1000).toStringAsFixed(2)} s in position' : ''}',
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
