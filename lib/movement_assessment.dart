import 'dart:io';

import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

import 'exercise_catalog.dart';

// Movement assessment: six 20-second functional moves scored per exercise,
// plus high knees counted in reps, with a per-rep or per-hold-second
// timeline from intervalInsights.

enum MovementCardKind {
  /// Side bends: the native score mapped onto 50-100.
  sideBend,

  /// Jefferson curl, overhead squat, knee raises: peak ROM x technique.
  hold,

  /// High knees: reps done.
  reps,
}

class MovementMove {
  final String detector;
  final String title;
  final MovementCardKind kind;
  final SMKitExercise exercise;

  const MovementMove(this.detector, this.title, this.kind, this.exercise);
}

const _seconds = 20;

SMKitExercise _timedExercise(
  String detector,
  String title,
  ScoringParams scoring, {
  String? side,
}) => SMKitExercise(
  detector: detector,
  prettyName: title,
  summaryTitle: title,
  totalSeconds: _seconds,
  videoInstruction: detector,
  side: side,
  uiElements: const [
    SMKitUIElement.timer,
    SMKitUIElement.gaugeOfMotion,
    SMKitUIElement.countdownTimer,
  ],
  scoringParams: scoring,
);

ScoringParams _rom(String target, {double factor = 0.5}) => ScoringParams(
  type: ScoringType.rom,
  scoreFactor: factor,
  targetTime: _seconds,
  targetRom: target,
);

String _sideBendTarget =
    ExerciseCatalog.byDetector['StandingSideBendRight']?.currentPlatformRomTarget ??
    (Platform.isIOS ? 'StandingSideBendLateralTorsoFlex' : 'SideBendLateralTorsoFlex');

/// High knees duration; the card reports the reps done in this time.
const highKneesSeconds = 30;

final List<MovementMove> movementMoves = [
  MovementMove(
    'JeffersonCurl',
    'Jefferson Curl',
    MovementCardKind.hold,
    _timedExercise('JeffersonCurl', 'Jefferson Curl', _rom('JeffersonCurlHandsReach')),
  ),
  MovementMove(
    'StandingSideBendRight',
    'Standing Side Bend — Right',
    MovementCardKind.sideBend,
    _timedExercise('StandingSideBendRight', 'Standing Side Bend — Right', _rom(_sideBendTarget), side: 'right'),
  ),
  MovementMove(
    'StandingSideBendLeft',
    'Standing Side Bend — Left',
    MovementCardKind.sideBend,
    _timedExercise('StandingSideBendLeft', 'Standing Side Bend — Left', _rom(_sideBendTarget), side: 'left'),
  ),
  MovementMove(
    'SquatRegularOverheadStatic',
    'Overhead Squat',
    MovementCardKind.hold,
    _timedExercise('SquatRegularOverheadStatic', 'Overhead Squat', _rom('HipCreaseDepth', factor: 0.9)),
  ),
  MovementMove(
    'StandingKneeRaiseRight',
    'Single-Leg Raise — Right',
    MovementCardKind.hold,
    _timedExercise(
      'StandingKneeRaiseRight',
      'Single-Leg Raise — Right',
      ScoringParams.targetTime(targetTime: _seconds, scoreFactor: 0.5),
      side: 'right',
    ),
  ),
  MovementMove(
    'StandingKneeRaiseLeft',
    'Single-Leg Raise — Left',
    MovementCardKind.hold,
    _timedExercise(
      'StandingKneeRaiseLeft',
      'Single-Leg Raise — Left',
      ScoringParams.targetTime(targetTime: _seconds, scoreFactor: 0.5),
      side: 'left',
    ),
  ),
  MovementMove(
    'HighKnees',
    'High Knees',
    MovementCardKind.reps,
    SMKitExercise(
      detector: 'HighKnees',
      prettyName: 'High Knees',
      summaryTitle: 'High Knees',
      totalSeconds: highKneesSeconds,
      videoInstruction: 'HighKnees',
      uiElements: const [SMKitUIElement.repsCounter, SMKitUIElement.timer],
      // A custom assessment needs a scoring target; the card shows reps done.
      scoringParams: ScoringParams.targetReps(targetReps: 40),
    ),
  ),
];

SMKitWorkout movementAssessmentWorkout() => SMKitWorkout(
  id: 'demo-movement-assessment',
  name: 'Movement Assessment',
  exercises: [for (final move in movementMoves) move.exercise],
);

// ---------------------------------------------------------------- scoring

double _clamp(num? value) {
  if (value == null || !value.isFinite) return 0;
  return value.clamp(0, 1).toDouble();
}

/// Scores above 1 are on a 0-100 scale.
double? _normalize(num? value) {
  if (value == null || !value.isFinite) return null;
  return _clamp(value > 1 ? value / 100 : value);
}

double _ratio(num? part, num? whole) =>
    whole == null || whole <= 0 ? 0 : _clamp((part ?? 0) / whole);

/// Colour band of a 0-1 value.
enum ScoreBand { low, moderate, excellent }

ScoreBand bandOf(double value) => value < 0.33
    ? ScoreBand.low
    : value < 0.66
    ? ScoreBand.moderate
    : ScoreBand.excellent;

class MovementMetric {
  final String title;

  /// 0-1, drives the band marker; null when not measured.
  final double? value;
  final String display;

  const MovementMetric(this.title, this.value, this.display);

  static MovementMetric percent(String title, double? value) => MovementMetric(
    title,
    value,
    value == null ? 'Not measured' : '${(_clamp(value) * 100).round()}%',
  );
}

/// State of one row of the per-rep or per-second timeline.
enum IntervalMark { clean, corrected, outOfPosition, untracked }

class TimelineEntry {
  final SMKitFormInterval row;
  final IntervalMark mark;

  /// Share of the second spent in position (holds), 0-1.
  final double fill;

  const TimelineEntry(this.row, this.mark, this.fill);

  String get title => row.kind == 'rep'
      ? 'Rep ${row.index}'
      : 'Hold second ${row.index}${row.repetition == null ? '' : ' · set ${row.repetition}'}';

  String get description {
    final base = switch (row.form) {
      'clean' => 'Clean form',
      'correction' => 'Form correction',
      'outOfPosition' => 'Out of position',
      _ => 'Tracking unavailable',
    };
    final cues = row.feedbackIds
        .map((id) => id.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}'))
        .join(' · ');
    return cues.isEmpty ? base : '$base · $cues';
  }

  static TimelineEntry from(SMKitFormInterval row) {
    if (row.kind == 'holdSecond') {
      final length = (row.endMs - row.startMs).clamp(1, 1 << 31);
      final inPosition = row.inPositionMs ?? 0;
      final mark = (row.trackedMs ?? 0) <= 0
          ? IntervalMark.untracked
          : inPosition <= 0
          ? IntervalMark.outOfPosition
          : row.form == 'correction'
          ? IntervalMark.corrected
          : IntervalMark.clean;
      return TimelineEntry(row, mark, _clamp(inPosition / length));
    }
    final mark = switch (row.form) {
      'clean' => IntervalMark.clean,
      'correction' => IntervalMark.corrected,
      _ => IntervalMark.untracked,
    };
    return TimelineEntry(row, mark, 1);
  }
}

class MovementCard {
  final MovementMove move;
  final SMKitExerciseData? data;

  /// "Final score" (truncated); null for high knees or when missing.
  final int? finalScore;

  /// 0-1 value behind the card's colour stripe.
  final double bandValue;
  final List<MovementMetric> metrics;
  final List<TimelineEntry> timeline;

  /// High knees.
  final int? reps;
  final int? cleanReps;
  final int? correctedReps;
  final double? secondsPerRep;

  /// Rep from which the pace slowed, if it did.
  final int? slowFromRep;

  /// Seconds held, from the per-second rows when tracked, else the SDK.
  final double? heldSeconds;

  const MovementCard({
    required this.move,
    required this.data,
    this.finalScore,
    this.bandValue = 0,
    this.metrics = const [],
    this.timeline = const [],
    this.reps,
    this.cleanReps,
    this.correctedReps,
    this.secondsPerRep,
    this.slowFromRep,
    this.heldSeconds,
  });

  bool get measured => data != null;
}

class MovementAssessmentSummary {
  final List<MovementCard> cards;
  final num? totalTime;
  final String? startTime;

  const MovementAssessmentSummary(this.cards, {this.totalTime, this.startTime});

  /// [romIsPercent]: iOS reports peak ROM from 0 to 100, Android from 0 to 1.
  factory MovementAssessmentSummary.fromSummary(Object summary, {bool? romIsPercent}) {
    final exercises = switch (summary) {
      SMKitAssessmentSummaryData data => data.exercises,
      SMCustomWorkoutData data => data.exercises ?? const <SMKitExerciseData>[],
      _ => const <SMKitExerciseData>[],
    };
    final timing = switch (summary) {
      SMKitAssessmentSummaryData data => (data.totalTime, data.startTime),
      SMCustomWorkoutData data => (data.totalTime, data.startTime),
      _ => (null, null),
    };
    return MovementAssessmentSummary(
      fromExercises(exercises, romIsPercent: romIsPercent),
      totalTime: timing.$1,
      startTime: timing.$2,
    );
  }

  static List<MovementCard> fromExercises(
    List<SMKitExerciseData> exercises, {
    bool? romIsPercent,
  }) {
    final percent = romIsPercent ?? Platform.isIOS;
    final used = <int>{};
    final cards = <MovementCard>[];
    for (final move in movementMoves) {
      SMKitExerciseData? data;
      for (var i = 0; i < exercises.length; i++) {
        final e = exercises[i];
        if (used.contains(i)) continue;
        if (e.exerciseInfo?.exerciseID == move.detector || e.originalDetector == move.detector) {
          used.add(i);
          data = e;
          break;
        }
      }
      cards.add(data == null ? MovementCard(move: move, data: null) : _card(move, data, percent));
    }
    return cards;
  }

  static MovementCard _card(MovementMove move, SMKitExerciseData data, bool romIsPercent) {
    final timeline = (data.intervalInsights ?? const <SMKitFormInterval>[])
        .map(TimelineEntry.from)
        .toList();
    if (move.kind == MovementCardKind.reps) return _repsCard(move, data, timeline);

    final total = (data.exerciseInfo?.totalTime ?? 0) > 0
        ? data.exerciseInfo!.totalTime!
        : move.exercise.totalSeconds ?? _seconds;
    final holdRows = (data.intervalInsights ?? const <SMKitFormInterval>[])
        .where((row) => row.kind == 'holdSecond')
        .toList();
    final tracked = holdRows.any((row) => (row.trackedMs ?? 0) > 0);
    final sdkTime = data.timeInPosition;
    final perfect = data.timeInPositionPerfect ?? sdkTime;

    // Held seconds from inPositionMs when the hold was tracked.
    double? held = sdkTime?.toDouble();
    if (tracked) {
      final ms = holdRows.fold<int>(0, (sum, row) => sum + ((row.inPositionMs ?? 0) < 0 ? 0 : row.inPositionMs ?? 0));
      held = (ms / 1000).roundToDouble();
      if (held > total) held = total.toDouble();
    }

    final metrics = <MovementMetric>[];
    if (held != null) {
      // One decimal, floored.
      final shown = ((held < total ? held : total) * 10 + 0.000001).floor() / 10;
      final text = shown == shown.roundToDouble() ? '${shown.round()}' : shown.toStringAsFixed(1);
      metrics.add(MovementMetric('Time in position', _ratio(shown, total), '$text sec / ${total.round()} sec total'));
    }
    final rawPeak = data.peakRangeOfMotion ??
        switch (data.summaryBreakdown?.performance) {
          SMKitRomPerformance p => p.peakRangeOfMotion,
          _ => null,
        };
    final peak = rawPeak == null || !rawPeak.isFinite || rawPeak < 0
        ? null
        : _clamp(romIsPercent ? rawPeak / 100 : rawPeak);
    final maxRom = peak == null ? null : MovementMetric.percent('Max ROM', peak);

    if (move.kind == MovementCardKind.sideBend) {
      final breakdown = data.summaryBreakdown;
      final firstScore = [
        data.totalScore,
        data.totalScoreSegmented,
        data.techniqueScore,
        data.performanceScore,
        breakdown?.technique?.techniqueScore,
        breakdown?.performance?.performanceScore,
      ].firstWhere((v) => v != null, orElse: () => null);
      final raw = _normalize(firstScore) ?? _ratio(perfect, _seconds);
      final score = _clamp(raw);
      final flexibility = score > (peak ?? 0) ? score : (peak ?? 0);
      final control = score;
      return MovementCard(
        move: move,
        data: data,
        finalScore: score > 0 ? (score * 100 / 2 + 50).truncate() : 0,
        bandValue: score,
        metrics: [
          MovementMetric.percent('Flexibility and core activation', flexibility),
          MovementMetric.percent('Shoulder-elbow postural control', control),
          ...metrics,
          ?maxRom,
        ],
        timeline: timeline,
        heldSeconds: held,
      );
    }

    // Holds: in-position technique is clean time over in-position time from
    // the per-second rows, else perfect time over held time.
    double quality;
    final inPositionMs = holdRows.fold<int>(0, (s, r) => s + (r.inPositionMs ?? 0));
    if (tracked && inPositionMs > 0) {
      final cleanMs = holdRows.fold<int>(0, (s, r) => s + (r.cleanMs ?? 0));
      quality = _ratio(cleanMs, inPositionMs);
    } else {
      quality = _ratio(perfect, sdkTime);
    }
    final score = _clamp(peak ?? 0) * _clamp(quality);
    return MovementCard(
      move: move,
      data: data,
      finalScore: (score * 100).truncate(),
      bandValue: score,
      metrics: [
        ...metrics,
        ?maxRom,
        MovementMetric.percent('Average in-position technique', _clamp(quality)),
      ],
      timeline: timeline,
      heldSeconds: held,
    );
  }


  static MovementCard _repsCard(MovementMove move, SMKitExerciseData data, List<TimelineEntry> timeline) {
    final reps = data.repsPerformed?.round() ?? 0;
    final repRows = timeline.where((e) => e.row.kind == 'rep').toList()
      ..sort((a, b) => a.row.index.compareTo(b.row.index));
    final clean = repRows.where((e) => e.mark == IntervalMark.clean).length;
    final corrected = repRows.where((e) => e.mark == IntervalMark.corrected).length;

    // The first rep's clock includes getting into position, so skip it.
    final timed = <double>[
      for (var i = 1; i < repRows.length; i++)
        if (repRows[i].row.startMs > 0 && repRows[i].row.endMs > repRows[i].row.startMs)
          (repRows[i].row.endMs - repRows[i].row.startMs) / 1000,
    ];
    final average = timed.isEmpty ? null : timed.reduce((a, b) => a + b) / timed.length;
    final seconds = data.exerciseInfo?.totalTime;
    return MovementCard(
      move: move,
      data: data,
      bandValue: 1,
      metrics: [
        MovementMetric('Reps done', null, '$reps'),
        if (seconds != null && seconds > 0)
          MovementMetric('Pace', null, '${(reps / seconds * 60).round()} reps per min'),
        if (repRows.isNotEmpty) MovementMetric('Clean reps', null, '$clean of ${repRows.length}'),
        if (average != null) MovementMetric('Time per rep', null, '${average.toStringAsFixed(2)} s'),
        if (data.heartRatePeak != null) MovementMetric('Peak heart rate', null, '${data.heartRatePeak} bpm'),
      ],
      timeline: timeline,
      reps: reps,
      cleanReps: repRows.isEmpty ? null : clean,
      correctedReps: repRows.isEmpty ? null : corrected,
      secondsPerRep: average,
      slowFromRep: _slowFrom(timed, reps),
    );
  }

  /// Tempo rule: 8+ timed reps; an even head (each rep at most 1.25x
  /// the head's median), then every later rep 1.25x-4x slower. Returns the
  /// first slow rep number (reps are numbered from 2 because rep 1 is untimed).
  static int? _slowFrom(List<double> timed, int reps) {
    final n = timed.length;
    if (n < 8 || n < reps - 1) return null;
    for (var split = 5; split <= n - 3; split++) {
      final head = timed.sublist(0, split)..sort();
      final even = head[head.length ~/ 2];
      final headOk = timed.sublist(0, split).every((s) => s <= even * 1.25);
      final tailOk = timed.sublist(split).every((s) => s > even * 1.25 && s <= even * 4);
      if (headOk && tailOk) return split + 2;
    }
    return null;
  }
}
