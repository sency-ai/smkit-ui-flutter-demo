import 'package:flutter/material.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

import 'WorkoutResultScreen.dart';
import 'body_check.dart';
import 'demo_event_log.dart';
import 'demo_settings.dart';

/// Runs [check] as a custom assessment and turns the summary into a score
/// per body area with SMKitBodyCheck, per-move numbers and left/right
/// balance, then compares it with the previous run.
class BodyCheckScreen extends StatefulWidget {
  final SmkitUiFlutterPlugin plugin;
  final DemoSettings settings;
  final SMKitBodyCheck check;
  final String title;

  /// Shared event handling. Summaries are shown here, not on the generic
  /// result screen.
  final void Function(SMKitStatus) onHandle;

  const BodyCheckScreen({
    super.key,
    required this.plugin,
    required this.settings,
    required this.onHandle,
    required this.check,
    this.title = 'Body Check',
  });

  @override
  State<BodyCheckScreen> createState() => _BodyCheckScreenState();
}

class _BodyCheckScreenState extends State<BodyCheckScreen> {
  final _store = BodyCheckStore.instance;
  SMKitBodyCheck get _check => widget.check;
  List<SMKitBodyCheckResult> get _history => _store.resultsOf(_check);
  SMKitBodyCheckResult? _result;
  Object? _summary;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _store.load().then((_) {
      if (mounted && _history.isNotEmpty) {
        setState(() => _result = _history.last);
      }
    });
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await widget.settings.applyTo(widget.plugin);
      await widget.plugin.startCustomizedAssessment(
        assessment: _check.toAssessment(),
        modifications: widget.settings.modifications,
        onHandle: _onStatus,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start the Body check: $error')),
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
    final result = _check.resultFrom(data as SMKitData);
    DemoEventLog.instance.add('${widget.title} result', result.toJson());
    _store.add(result);
    if (mounted) {
      setState(() {
        _result = result;
        _summary = data;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (_history.isNotEmpty)
            IconButton(
              tooltip: 'Clear history',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _store.clearCheck(_check);
                if (mounted) setState(() => _result = null);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (result == null) _intro(context) else _resultView(context, result),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _starting ? null : _start,
            child: Text(
              result == null ? 'Start ${widget.title.toLowerCase()}' : 'Check again',
            ),
          ),
          if (_summary != null)
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WorkoutResultScreen(workoutResult: _summary!),
                ),
              ),
              child: const Text('Show the full summary'),
            ),
          if (_history.length > 1) _historyList(context),
        ],
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final byArea = <String, List<String>>{};
    for (final move in _check.moves) {
      byArea.putIfAbsent(move.category, () => []).add(move.detector);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_check.moves.length} moves, scored per body area out of 100: '
          'how much of each move\'s target the user reached.',
        ),
        const SizedBox(height: 12),
        for (final entry in byArea.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(BodyArea.label(entry.key)),
            subtitle: Text(entry.value.join(', ')),
          ),
      ],
    );
  }

  Widget _resultView(BuildContext context, SMKitBodyCheckResult result) {
    final previous = _store.previousFor(result);
    final progress = previous == null ? null : result.progressSince(previous);
    final focus = result.focusCategory;
    final strength = result.strengthCategory;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Body score',
                style: theme.textTheme.titleLarge,
              ),
            ),
            Text(
              '${result.bodyScorePercent ?? '—'}',
              style: theme.textTheme.displaySmall,
            ),
            const Text(' / 100'),
          ],
        ),
        Text(
          '${MaterialLocalizations.of(context).formatMediumDate(result.checkedAt.toLocal())}'
          '${result.durationSeconds == null ? '' : ' · ${(result.durationSeconds! / 60).round()} min'}'
          ' · ${result.measuredMoveCount} of ${result.moves.isEmpty ? _check.moves.length : result.moves.length} moves',
        ),
        if (!result.isComplete && result.moves.isNotEmpty)
          const Text('Some moves were skipped; their areas use the rest.'),
        if (focus != null) ...[
          const SizedBox(height: 8),
          Text(
            strength == null
                ? '${BodyArea.label(focus)} is the one to work on.'
                : 'Strong ${BodyArea.label(strength).toLowerCase()}. '
                      '${BodyArea.label(focus)} is the one to work on.',
            style: theme.textTheme.titleMedium,
          ),
        ],
        const SizedBox(height: 12),
        for (final area in _check.categories)
          if (result.categoryScores[area] != null)
            _areaRow(
              context,
              area,
              result.categoryScores[area]!,
              tag: area == focus
                  ? 'Your goal'
                  : area == strength
                  ? 'Your strength'
                  : null,
              change: progress?.categoryChanges[area],
            ),
        if (focus != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Goal for the next check: ${BodyArea.label(focus)} '
              '${result.percent(focus)}% → '
              '${(result.percent(focus)! + bodyCheckGoalStep).clamp(0, 100)}%'
              '${previous != null && progress!.reached(focus, (previous.categoryScores[focus] ?? 0) + bodyCheckGoalStep) ? ' (last goal reached)' : ''}',
            ),
          ),
        if (progress?.bodyScoreChange != null)
          Text(
            'Since the last check: '
            '${_signed(progress!.bodyScoreChange!)} points',
          ),
        if (result.moves.isNotEmpty) _details(context, result),
      ],
    );
  }

  /// Per-move numbers and left/right balance; only for a result from this
  /// session (saved results keep the area scores only).
  Widget _details(BuildContext context, SMKitBodyCheckResult result) {
    final summary = AssessmentSummary.from(result);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('Moves', style: theme.textTheme.titleMedium),
        for (final move in summary.moves)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(move.detector),
            subtitle: Text(move.detail ?? 'Not measured'),
            trailing: Text(move.percent == null ? '—' : '${move.percent}%'),
          ),
        if (summary.sides.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Left / right', style: theme.textTheme.titleMedium),
          for (final side in summary.sides)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(side.move),
              subtitle: Text(
                side.weakerSide == null
                    ? 'Balanced'
                    : 'Weaker on the ${side.weakerSide} (${side.gap} points)',
              ),
              trailing: Text('L ${side.left}% · R ${side.right}%'),
            ),
        ],
      ],
    );
  }

  bool _isRomArea(String area) => _check.moves
      .where((move) => move.category == area)
      .every((move) => move.exercise.scoringParams?.type == ScoringType.rom);

  static String _signed(double value) =>
      '${value >= 0 ? '+' : ''}${value.round()}';

  Widget _areaRow(
    BuildContext context,
    String area,
    double score, {
    String? tag,
    double? change,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(BodyArea.label(area))),
              if (change != null) Text('${_signed(change)}  '),
              Text('${score.round()}% ${_isRomArea(area) ? 'of full range' : 'of target'}'),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: score / 100, minHeight: 8),
          if (tag != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tag, style: Theme.of(context).textTheme.labelMedium),
            ),
        ],
      ),
    );
  }

  Widget _historyList(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('History', style: Theme.of(context).textTheme.titleMedium),
        for (final past in _history.reversed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              MaterialLocalizations.of(
                context,
              ).formatMediumDate(past.checkedAt.toLocal()),
            ),
            subtitle: Text(
              _check.categories
                  .where((area) => past.categoryScores[area] != null)
                  .map((area) => '${BodyArea.label(area)} ${past.percent(area)}%')
                  .join(' · '),
            ),
            trailing: Text('${past.bodyScorePercent ?? '—'}'),
            onTap: () => setState(() => _result = past),
          ),
      ],
    );
  }
}
