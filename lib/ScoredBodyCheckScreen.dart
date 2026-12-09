import 'package:flutter/material.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

import 'WorkoutResultScreen.dart';
import 'demo_event_log.dart';
import 'demo_settings.dart';
import 'scored_body_check.dart';

/// Runs the scored Body check as a regular workout and shows its own summary: a score per move,
/// per category and overall, with a per-rep or per-second timeline for each move.
class ScoredBodyCheckScreen extends StatefulWidget {
  final SmkitUiFlutterPlugin plugin;
  final DemoSettings settings;

  /// Shared event handling. The summary is shown here, not on the generic result screen.
  final void Function(SMKitStatus) onHandle;

  const ScoredBodyCheckScreen({
    super.key,
    required this.plugin,
    required this.settings,
    required this.onHandle,
  });

  @override
  State<ScoredBodyCheckScreen> createState() => _ScoredBodyCheckScreenState();
}

class _ScoredBodyCheckScreenState extends State<ScoredBodyCheckScreen> {
  ScoredBodyCheckReport? _report;
  SMCustomWorkoutData? _summary;
  bool _starting = false;

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await widget.settings.applyTo(widget.plugin);
      await widget.plugin.startCustomizedWorkout(
        workout: scoredBodyCheckWorkout(),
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
    if (data is! SMCustomWorkoutData) return;
    // This screen started the workout, so the summary is the Body check's even when the
    // user left before the first move was recorded.
    final report = scoredBodyCheckReport(data, allowEmpty: true);
    DemoEventLog.instance.add('Scored Body check result', {
      'exercises': data.exercises?.length ?? 0,
      'bodyScore': report?.bodyScore,
      'movesPerformed': report?.movesPerformed,
    });
    if (mounted) {
      setState(() {
        _report = report;
        _summary = data;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    if (report != null) {
      return ScoredBodyCheckSummaryView(
        report: report,
        onDone: () => setState(() => _report = null),
        onShowRaw: _summary == null
            ? null
            : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WorkoutResultScreen(workoutResult: _summary!),
                  ),
                ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Body check (7 moves)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Six mobility and balance holds and high knees, 20 seconds each, with the phone '
            'on the floor. Each move is scored 0–100 and the app shows its own summary.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          for (final move in scoredBodyCheckMoves)
            ListTile(
              dense: true,
              title: Text(move.title),
              subtitle: Text('${move.category} · ${move.detector}'),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _starting ? null : _start,
            child: const Text('Start body check'),
          ),
        ],
      ),
    );
  }
}

const _background = Color(0xFF102A4C);
const _muted = Color(0xFF9FB3CC);
const _soft = Color(0xFFC9D6E8);

/// A "Your starting point" summary built from a [ScoredBodyCheckReport].
class ScoredBodyCheckSummaryView extends StatelessWidget {
  final ScoredBodyCheckReport report;
  final VoidCallback onDone;
  final VoidCallback? onShowRaw;

  const ScoredBodyCheckSummaryView({
    super.key,
    required this.report,
    required this.onDone,
    this.onShowRaw,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primaryContainer;
    final date = _formatDate(report.startTime);
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('BODY CHECK${date != null ? ' · $date' : ''}',
                          style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      const Text('Your starting point',
                          style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        '${report.minutes} min · ${report.movesPerformed} of ${report.moves.length} moves',
                        style: const TextStyle(color: _soft, fontSize: 15),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 8),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${report.bodyScore}',
                          style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
                      const Text('of 100', style: TextStyle(color: _soft, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _Card(
              children: [
                const Text('WHERE YOUR BODY IS TODAY',
                    style: TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(report.headline,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                for (final category in report.categories) _CategoryBar(category: category, accent: accent),
                const Text("% = the average score of the category's moves, out of 100.",
                    style: TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 8),
              child: Text('MOVE BY MOVE',
                  style: TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            for (final move in report.moves) _MoveCard(move: move, accent: accent),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: _background,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: onDone,
              child: const Text('Done', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            if (onShowRaw != null)
              TextButton(
                onPressed: onShowRaw,
                child: Text('Show the full summary', style: TextStyle(color: accent)),
              ),
          ],
        ),
      ),
    );
  }

  static String? _formatDate(String? iso) {
    if (iso == null) return null;
    final date = DateTime.tryParse(iso);
    if (date == null) return null;
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    return '${days[date.weekday - 1]} ${date.day} ${months[date.month - 1]}';
  }
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 0.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  const _Tag(this.text, {required this.color, required this.background});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(color: color, fontSize: 13)),
      );
}

class _CategoryBar extends StatelessWidget {
  final ScoredCategoryResult category;
  final Color accent;
  const _CategoryBar({required this.category, required this.accent});

  @override
  Widget build(BuildContext context) {
    final tag = category.isGoal ? 'Your goal' : (category.isStrength ? 'Your strength' : null);
    final textColor = tag != null ? Colors.white : _muted;
    final gap = category.sideGap;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(category.category,
                    style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.w600)),
              ),
              category.measured
                  ? Text('${category.score}%',
                      style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.w800))
                  : const Text('not measured', style: TextStyle(color: _soft, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: category.score / 100,
              minHeight: 12,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              color: tag != null ? accent : const Color(0xFF8A9BB0),
            ),
          ),
          if (tag != null || gap != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (tag != null) _Tag(tag, color: accent, background: accent.withValues(alpha: 0.18)),
                if (gap != null)
                  _Tag('${gap.weakerSide} side −${gap.points}',
                      color: _soft, background: Colors.white.withValues(alpha: 0.08)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MoveCard extends StatelessWidget {
  final ScoredMoveResult move;
  final Color accent;
  const _MoveCard({required this.move, required this.accent});

  @override
  Widget build(BuildContext context) => _Card(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(move.move.title,
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('${move.move.category} · ${move.headlineTitle}',
                        style: const TextStyle(color: _muted, fontSize: 13)),
                  ],
                ),
              ),
              Text(move.headline,
                  style: TextStyle(
                      color: move.performed ? Colors.white : _muted, fontSize: 28, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          for (final metric in move.metrics)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 0.5)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(metric.title, style: const TextStyle(color: _soft, fontSize: 14))),
                  Text(metric.display,
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          if (move.timeline.isNotEmpty) _Timeline(move: move, accent: accent),
        ],
      );
}

/// One mark per rep or held second; tap one for its form, cues and timing.
class _Timeline extends StatefulWidget {
  final ScoredMoveResult move;
  final Color accent;
  const _Timeline({required this.move, required this.accent});

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  int _selected = 0;

  Color _color(TimelineMarkKind kind) => switch (kind) {
        TimelineMarkKind.clean => widget.accent,
        TimelineMarkKind.corrected => Colors.white,
        TimelineMarkKind.outOfPosition => const Color(0xFF8A9BB0),
        TimelineMarkKind.untracked => const Color(0xFF5C6F88),
      };

  String _legend(TimelineMarkKind kind, bool hold) => switch (kind) {
        TimelineMarkKind.clean => hold ? 'Clean hold' : 'Clean',
        TimelineMarkKind.corrected => 'Corrected',
        TimelineMarkKind.outOfPosition => 'Out of position',
        TimelineMarkKind.untracked => 'No tracking',
      };

  Widget _mark(TimelineMark mark, {double width = 14, double height = 28}) {
    final color = _color(mark.mark);
    final filled = mark.mark == TimelineMarkKind.clean || mark.mark == TimelineMarkKind.corrected;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(3),
      ),
      alignment: Alignment.bottomCenter,
      child: filled
          ? FractionallySizedBox(heightFactor: mark.fill, widthFactor: 1, child: ColoredBox(color: color))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final marks = widget.move.timeline;
    final hold = widget.move.timelineTitle?.startsWith('Hold') ?? false;
    final point = marks[_selected.clamp(0, marks.length - 1)];
    final kinds = {for (final m in marks) m.mark};
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text((widget.move.timelineTitle ?? '').toUpperCase(),
              style: const TextStyle(color: _muted, fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            children: [
              for (final kind in kinds)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  _mark(TimelineMark(
                      index: 0, mark: kind, fill: 1, title: '', status: '', form: '', timing: ''),
                      width: 7, height: 12),
                  const SizedBox(width: 5),
                  Text(_legend(kind, hold),
                      style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: marks.length,
              separatorBuilder: (_, _) => const SizedBox(width: 5),
              itemBuilder: (context, i) {
                final active = i == _selected;
                return GestureDetector(
                  onTap: () => setState(() => _selected = i),
                  child: Semantics(
                    label: '${marks[i].title}, ${marks[i].status}, ${marks[i].form}',
                    child: Container(
                      width: 44,
                      padding: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: active ? widget.accent.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: active ? widget.accent : Colors.transparent, width: 1.5),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _mark(marks[i]),
                          const SizedBox(height: 4),
                          Text('${marks[i].index}',
                              style: TextStyle(
                                  color: active ? Colors.white : _soft,
                                  fontSize: 11,
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text('${point.title}${point.bpm != null ? '  ·  ${point.bpm} bpm' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          if (hold && point.status != point.form)
            Text(point.status, style: const TextStyle(color: _soft, fontSize: 13)),
          Text(point.form, style: const TextStyle(color: _soft, fontSize: 13)),
          if (point.timing.isNotEmpty)
            Text(point.timing, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    );
  }
}
