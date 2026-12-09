import 'dart:math' as math;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

/// How a move of the scored Body check is scored.
/// - [measuredHold]: Max ROM × average in-position technique.
/// - [sideBend]: the SDK score shown as `score / 2 + 50`.
/// - [speed]: the SDK speed score, with the reps done.
enum ScoredMoveScoring { measuredHold, sideBend, speed }

class ScoredBodyCheckMove {
  final String detector;
  final String title;
  final String category;
  final int seconds;
  final ScoredMoveScoring scoring;
  final List<SMKitUIElement> uiElements;
  final ScoringParams Function() params;
  final String? side;

  const ScoredBodyCheckMove({
    required this.detector,
    required this.title,
    required this.category,
    required this.scoring,
    required this.uiElements,
    required this.params,
    this.seconds = 20,
    this.side,
  });
}

const _holdUi = [
  SMKitUIElement.timer,
  SMKitUIElement.gaugeOfMotion,
  SMKitUIElement.countdownTimer,
];

ScoringParams _rom(String targetRom, [double scoreFactor = 0.5]) => ScoringParams(
      type: ScoringType.rom,
      scoreFactor: scoreFactor,
      targetTime: 20,
      targetRom: targetRom,
    );

ScoringParams _time() =>
    ScoringParams(type: ScoringType.time, scoreFactor: 0.5, targetTime: 20);

ScoringParams _reps() =>
    ScoringParams(type: ScoringType.reps, scoreFactor: 0.8, targetReps: 20);

/// Six mobility and balance holds and High knees, 20 seconds each. `rom` scoring needs a
/// `targetRom` feedback type, or the SDK throws `ScoringParamsErrors.MissingTargetRom`.
/// The categories are this app's choice.
const scoredBodyCheckMoves = [
  ScoredBodyCheckMove(
    detector: 'StandingSideBendRight', title: 'Standing Side Bend — Right', category: 'Mobility',
    scoring: ScoredMoveScoring.sideBend, uiElements: _holdUi, side: 'right',
    params: _sideBend,
  ),
  ScoredBodyCheckMove(
    detector: 'StandingSideBendLeft', title: 'Standing Side Bend — Left', category: 'Mobility',
    scoring: ScoredMoveScoring.sideBend, uiElements: _holdUi, side: 'left',
    params: _sideBend,
  ),
  ScoredBodyCheckMove(
    detector: 'JeffersonCurl', title: 'Jefferson Curl', category: 'Mobility',
    scoring: ScoredMoveScoring.measuredHold, uiElements: _holdUi,
    params: _jeffersonCurl,
  ),
  ScoredBodyCheckMove(
    detector: 'SquatRegularOverheadStatic', title: 'Overhead Squat', category: 'Lower body',
    scoring: ScoredMoveScoring.measuredHold, uiElements: _holdUi,
    params: _overheadSquat,
  ),
  ScoredBodyCheckMove(
    detector: 'StandingKneeRaiseRight', title: 'Single-Leg Raise — Right', category: 'Balance',
    scoring: ScoredMoveScoring.measuredHold, uiElements: _holdUi, side: 'right',
    params: _time,
  ),
  ScoredBodyCheckMove(
    detector: 'StandingKneeRaiseLeft', title: 'Single-Leg Raise — Left', category: 'Balance',
    scoring: ScoredMoveScoring.measuredHold, uiElements: _holdUi, side: 'left',
    params: _time,
  ),
  ScoredBodyCheckMove(
    detector: 'HighKnees', title: 'High Knees', category: 'Cardio',
    scoring: ScoredMoveScoring.speed,
    uiElements: [SMKitUIElement.timer, SMKitUIElement.repsCounter],
    params: _reps,
  ),
];

ScoringParams _sideBend() => _rom('StandingSideBendLateralTorsoFlex');
ScoringParams _jeffersonCurl() => _rom('JeffersonCurlHandsReach');
ScoringParams _overheadSquat() => _rom('HipCreaseDepth', 0.9);

/// High knees reps that count as a full speed score when the SDK reports none.
const highKneesFullSpeedReps = 20;

/// The scored Body check as a regular workout (`startCustomizedWorkout`), so no user-data
/// (age/gender) screen is shown. The phone is on the floor, adaptive ROM and guidance
/// suggestions are off, and the second side of a Right→Left pair gets the short intro.
///
/// The Android SDK rejects a workout whose exercises carry scoring params ("Customized
/// Workout can't have scoring params"), so by default they are sent on iOS only. Without
/// them the report scores each move from the measurements in the summary: time in
/// position, peak ROM, the per-second record and reps.
SMKitWorkout scoredBodyCheckWorkout({bool? withScoringParams}) {
  final scored = withScoringParams ?? defaultTargetPlatform != TargetPlatform.android;
  final exercises = <SMKitExercise>[];
  for (var i = 0; i < scoredBodyCheckMoves.length; i++) {
    final move = scoredBodyCheckMoves[i];
    final previous = i > 0 ? scoredBodyCheckMoves[i - 1].detector : null;
    final secondSide = previous != null &&
        previous != move.detector &&
        previous.replaceFirst('Right', 'Left') == move.detector;
    exercises.add(SMKitExercise(
      detector: move.detector,
      prettyName: move.title,
      totalSeconds: move.seconds,
      videoInstruction: move.detector,
      exerciseIntro: secondSide ? '${move.detector}Shortintro' : null,
      shortIntro: secondSide ? true : null,
      uiElements: move.uiElements,
      phonePosition: SMKitPhonePosition.floor,
      adaptiveRomFeedbackEnabled: false,
      enableGuidanceModeSuggestion: false,
      guidanceMode: move.scoring == ScoredMoveScoring.speed ? false : null,
      side: move.side,
      scoringParams: scored ? move.params() : null,
    ));
  }
  return SMKitWorkout(id: 'demo-scored-body-check', name: 'Body check', exercises: exercises);
}

// ---------- Per-rep / per-held-second record (interval insights) ----------

enum TimelineMarkKind { clean, corrected, outOfPosition, untracked }

/// One mark of the rep or hold timeline.
class TimelineMark {
  final int index;
  final TimelineMarkKind mark;

  /// 0–1: the part of a hold second spent in position (1 for reps).
  final double fill;
  final String title;
  final String status;

  /// Form and cues, e.g. "Form correction · Knees Inward".
  final String form;
  final String timing;
  final int? bpm;

  const TimelineMark({
    required this.index,
    required this.mark,
    required this.fill,
    required this.title,
    required this.status,
    required this.form,
    required this.timing,
    this.bpm,
  });
}

double _clamp01(num value) => value.isFinite ? value.clamp(0, 1).toDouble() : 0;

/// SDK scores are 0–100 or 0–1; this returns 0–1.
double? _normalize(num? value) {
  if (value == null || !value.isFinite) return null;
  return _clamp01(value > 1 ? value / 100 : value);
}

String _spaced(String id) =>
    id.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');
String _seconds(int ms) => '${(ms / 1000).toStringAsFixed(2)} s';

List<TimelineMark> timelineMarks(List<SMKitFormInterval> rows) => [
      for (final row in rows) _mark(row),
    ];

TimelineMark _mark(SMKitFormInterval row) {
  final hold = row.kind == 'holdSecond';
  final length = row.endMs - row.startMs;
  final tracked = (row.trackedMs ?? 0) > 0;
  final held = row.inPositionMs ?? 0;
  final TimelineMarkKind mark;
  final String status;
  if (hold) {
    mark = !tracked
        ? TimelineMarkKind.untracked
        : held <= 0
            ? TimelineMarkKind.outOfPosition
            : row.form == 'correction'
                ? TimelineMarkKind.corrected
                : TimelineMarkKind.clean;
    status = !tracked
        ? 'Tracking unavailable'
        : held <= 0
            ? 'Out of position'
            : held >= length
                ? 'In position'
                : 'Partly in position';
  } else {
    mark = row.form == 'clean'
        ? TimelineMarkKind.clean
        : row.form == 'correction'
            ? TimelineMarkKind.corrected
            : TimelineMarkKind.untracked;
    status = row.form == 'clean'
        ? 'Clean form'
        : row.form == 'correction'
            ? 'Form correction'
            : 'Tracking unavailable';
  }
  final formStatus = switch (row.form) {
    'clean' => 'Clean form',
    'correction' => 'Form correction',
    'outOfPosition' => 'Out of position',
    _ => 'Tracking unavailable',
  };
  final timing = hold
      ? (tracked ? '${_seconds(held)} in position of ${_seconds(length)}' : _seconds(length))
      : (row.startMs > 0 && length > 0 ? '${_seconds(length)} since previous rep' : '');
  return TimelineMark(
    index: row.index,
    mark: mark,
    fill: hold && row.inPositionMs != null && length > 0 ? _clamp01(held / length) : 1,
    title: '${hold ? 'Hold second' : 'Rep'} ${row.index}',
    status: status,
    form: [formStatus, ...row.feedbackIds.map(_spaced)].join(' · '),
    timing: timing,
    bpm: row.bpm,
  );
}

/// Seconds in position from the per-second record, capped to the exercise length.
double? _heldSecondsFrom(List<SMKitFormInterval> rows, int limitSeconds) {
  final seconds = rows.where((r) => r.kind == 'holdSecond').toList();
  if (!seconds.any((r) => (r.trackedMs ?? 0) > 0)) return null;
  final ms = seconds.fold<int>(0, (sum, r) => sum + math.max(0, r.inPositionMs ?? 0));
  return math.min(ms / 1000, limitSeconds.toDouble());
}

/// Average in-position technique: the clean share of in-position time.
double? _inPositionTechniqueFrom(List<SMKitFormInterval> rows) {
  final seconds =
      rows.where((r) => r.kind == 'holdSecond' && (r.inPositionMs ?? 0) > 0).toList();
  final inPosition = seconds.fold<int>(0, (sum, r) => sum + (r.inPositionMs ?? 0));
  if (inPosition <= 0) return null;
  final clean = seconds.fold<int>(
      0, (sum, r) => sum + math.min(r.cleanMs ?? 0, r.inPositionMs ?? 0));
  return _clamp01(clean / inPosition);
}

// ---------- Report ----------

class ScoredMetric {
  final String id;
  final String title;

  /// 0–1 for percentages and time, the count for repetitions.
  final double value;
  final String display;

  const ScoredMetric(this.id, this.title, this.value, this.display);
}

class ScoredMoveResult {
  final ScoredBodyCheckMove move;
  final bool performed;

  /// "Final score", "Speed score" or "Not performed".
  final String headlineTitle;

  /// 0–100; 0 when not performed.
  final int score;

  /// "62%", or "—" when not performed.
  final String headline;
  final List<ScoredMetric> metrics;

  /// High knees: reps done.
  final int? reps;
  final List<TimelineMark> timeline;

  /// "Hold timeline · seconds" or "Rep timeline".
  final String? timelineTitle;

  const ScoredMoveResult({
    required this.move,
    required this.performed,
    required this.headlineTitle,
    required this.score,
    required this.headline,
    required this.metrics,
    required this.timeline,
    this.reps,
    this.timelineTitle,
  });
}

class ScoredCategoryResult {
  final String category;

  /// 0–100: average score of the category's performed moves; 0 when none.
  final int score;
  final bool measured;
  final bool isGoal;
  final bool isStrength;

  /// For left/right pairs: the weaker side and the gap in points, when both were performed.
  final ({String weakerSide, int points})? sideGap;

  const ScoredCategoryResult({
    required this.category,
    required this.score,
    required this.measured,
    required this.isGoal,
    required this.isStrength,
    this.sideGap,
  });
}

class ScoredBodyCheckReport {
  /// 0–100: average of the performed moves' scores.
  final int bodyScore;
  final String headline;
  final List<ScoredCategoryResult> categories;
  final List<ScoredMoveResult> moves;
  final int movesPerformed;
  final int minutes;
  final String? startTime;

  const ScoredBodyCheckReport({
    required this.bodyScore,
    required this.headline,
    required this.categories,
    required this.moves,
    required this.movesPerformed,
    required this.minutes,
    this.startTime,
  });
}

/// Under this many seconds in position a hold was not performed.
const _minimumPerformedSeconds = 2.0;

ScoredMetric _timeRow(double seconds, int total) {
  final held = (math.min(seconds, total.toDouble()) * 10 + 0.000001).floor() / 10;
  final label = held == held.roundToDouble() ? held.toInt().toString() : held.toStringAsFixed(1);
  return ScoredMetric(
      'TimeInPosition', 'Time in position', total > 0 ? held / total : 0, '$label sec / $total sec total');
}

ScoredMetric _pctRow(String id, String title, double value) =>
    ScoredMetric(id, title, _clamp01(value), '${(_clamp01(value) * 100).round()}%');

ScoredMoveResult _moveResult(ScoredBodyCheckMove move, SMKitExerciseData? data) {
  final rows = data?.intervalInsights ?? const <SMKitFormInterval>[];
  final timeline = timelineMarks(rows);
  final timelineTitle = rows.isEmpty
      ? null
      : (rows.first.kind == 'holdSecond' ? 'Hold timeline · seconds' : 'Rep timeline');
  ScoredMoveResult notPerformed([List<ScoredMetric> metrics = const [], int? reps]) =>
      ScoredMoveResult(
        move: move, performed: false, headlineTitle: 'Not performed', score: 0, headline: '—',
        metrics: metrics, reps: reps, timeline: timeline, timelineTitle: timelineTitle,
      );
  ScoredMoveResult performed(String title, int score, List<ScoredMetric> metrics, [int? reps]) =>
      ScoredMoveResult(
        move: move, performed: true, headlineTitle: title, score: score, headline: '$score%',
        metrics: metrics, reps: reps, timeline: timeline, timelineTitle: timelineTitle,
      );
  if (data == null) return notPerformed();

  final configured = (data.configuredScore?['componentOutputs'] as Map?) ?? const {};
  final totalSeconds = (data.exerciseInfo?.totalTime ?? 0).round();
  final seconds = totalSeconds > 0 ? totalSeconds : move.seconds;

  if (move.scoring == ScoredMoveScoring.speed) {
    final reps = math.max(0, (data.repsPerformed ?? 0).round());
    final raw = _normalize(configured['speedScore'] as num?) ??
        _normalize(configured['totalScore'] as num?) ??
        _normalize(data.totalScore) ??
        _clamp01(reps / highKneesFullSpeedReps);
    final repsRow = ScoredMetric('Repetitions', 'Repetitions', reps.toDouble(), '$reps');
    if (reps == 0 && rows.isEmpty) return notPerformed([repsRow], reps);
    return performed('Speed score', (raw * 100).floor(), [repsRow], reps);
  }

  final heldSeconds = _heldSecondsFrom(rows, seconds) ?? (data.timeInPosition ?? 0).toDouble();
  final peakValue = data.peakRangeOfMotion;
  final peak = peakValue != null && peakValue >= 0 ? _clamp01(peakValue / 100) : null;
  final measured = <ScoredMetric>[
    _timeRow(heldSeconds, seconds),
    if (peak != null) _pctRow('MaxROM', 'Max ROM', peak),
  ];
  if (heldSeconds < _minimumPerformedSeconds) return notPerformed(measured);

  if (move.scoring == ScoredMoveScoring.sideBend) {
    final raw = [
          data.totalScore,
          data.totalScoreSegmented,
          data.techniqueScore,
          data.performanceScore,
          data.summaryBreakdown?.technique?.techniqueScore,
          data.summaryBreakdown?.performance?.performanceScore,
        ].map(_normalize).whereType<double>().firstOrNull ??
        _clamp01((data.timeInPositionPerfect ?? heldSeconds) / move.seconds);
    final score = raw > 0 ? (raw * 100 / 2 + 50).floor() : 0;
    return performed('Final score', score, [
      _pctRow('FlexibilityAndCoreMusslesActivity', 'Flexibility and core activation',
          _normalize(configured['FlexibilityAndCoreMusslesActivity'] as num?) ??
              math.max(raw, peak ?? 0)),
      _pctRow('ShoulderElbowPostureControl', 'Shoulder-elbow postural control',
          _normalize(configured['ShoulderElbowPostureControl'] as num?) ?? raw),
      ...measured,
    ]);
  }

  // Measured hold: Max ROM × average in-position technique.
  final perfect = data.timeInPositionPerfect;
  final quality = _inPositionTechniqueFrom(rows) ??
      (perfect != null && heldSeconds > 0 ? _clamp01(perfect / heldSeconds) : 0.0);
  final score = (_clamp01(peak ?? 0) * _clamp01(quality) * 100).floor();
  return performed('Final score', score,
      [...measured, _pctRow('AverageTechnique', 'Average in-position technique', quality)]);
}

String? _sideOf(String detector) =>
    detector.endsWith('Left') ? 'left' : (detector.endsWith('Right') ? 'right' : null);

double? _average(Iterable<num> values) =>
    values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;

/// Builds the report from the SDK summary, or null when it is not a scored Body check.
/// Pass [allowEmpty] when the summary is known to come from the Body check: a run that
/// ended before any move was recorded then reports every move as not performed.
ScoredBodyCheckReport? scoredBodyCheckReport(SMCustomWorkoutData summary, {bool allowEmpty = false}) {
  final byDetector = <String, SMKitExerciseData>{
    for (final e in summary.exercises ?? const <SMKitExerciseData>[])
      if (e.exerciseInfo?.exerciseID != null) e.exerciseInfo!.exerciseID!: e,
  };
  if (!allowEmpty && !scoredBodyCheckMoves.any((m) => byDetector.containsKey(m.detector))) return null;

  final moves = [for (final m in scoredBodyCheckMoves) _moveResult(m, byDetector[m.detector])];
  final order = <String>[];
  for (final m in scoredBodyCheckMoves) {
    if (!order.contains(m.category)) order.add(m.category);
  }
  final scored = [
    for (final category in order)
      () {
        final done = moves.where((m) => m.move.category == category && m.performed).toList();
        final left = done.where((m) => _sideOf(m.move.detector) == 'left').firstOrNull;
        final right = done.where((m) => _sideOf(m.move.detector) == 'right').firstOrNull;
        return (
          category: category,
          score: (_average(done.map((m) => m.score)) ?? 0).round(),
          measured: done.isNotEmpty,
          sideGap: left != null && right != null && left.score != right.score
              ? (
                  weakerSide: left.score < right.score ? 'left' : 'right',
                  points: (left.score - right.score).abs(),
                )
              : null,
        );
      }(),
  ];
  // One goal and one strength among measured categories; ties go to the earlier category.
  final measured = scored.where((c) => c.measured).toList();
  final goal = measured.isEmpty ? null : measured.reduce((a, b) => b.score < a.score ? b : a);
  final strength = measured.isEmpty ? null : measured.reduce((a, b) => b.score > a.score ? b : a);
  final distinct = goal != null && strength != null && goal.score != strength.score;
  final categories = [
    for (final c in scored)
      ScoredCategoryResult(
        category: c.category,
        score: c.score,
        measured: c.measured,
        isGoal: distinct && c.category == goal.category,
        isStrength: distinct && c.category == strength.category,
        sideGap: c.sideGap,
      ),
  ];
  final headline = distinct
      ? 'Strong ${strength.category.toLowerCase()}. ${goal.category} is the one to work on.'
      : (measured.isNotEmpty
          ? 'Balanced across the board. Keep it up.'
          : 'No moves were tracked. Try the Body check again.');
  final done = moves.where((m) => m.performed);
  final seconds = summary.totalTime ??
      (summary.exercises ?? const <SMKitExerciseData>[])
          .fold<num>(0, (sum, e) => sum + (e.exerciseInfo?.totalTime ?? 0));
  return ScoredBodyCheckReport(
    bodyScore: (_average(done.map((m) => m.score)) ?? 0).round(),
    headline: headline,
    categories: categories,
    moves: moves,
    movesPerformed: done.length,
    minutes: math.max(1, (seconds / 60).round()),
    startTime: summary.startTime?.isNotEmpty == true ? summary.startTime : null,
  );
}
