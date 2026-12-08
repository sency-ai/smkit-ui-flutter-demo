import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'exercise_catalog.dart';

/// Body areas the demo Body check scores.
abstract final class BodyArea {
  static const mobility = 'mobility';
  static const lowerBody = 'lowerBody';
  static const balance = 'balance';

  static String label(String area) => switch (area) {
    mobility => 'Mobility',
    lowerBody => 'Lower body',
    balance => 'Balance',
    _ => area,
  };
}

/// Points added to the focus area for the next check's goal.
const bodyCheckGoalStep = 8;

SMKitExercise _exercise(String detector, int seconds, ScoringParams scoring) {
  final entry = ExerciseCatalog.byDetector[detector];
  return SMKitExercise(
    detector: detector,
    prettyName: detector,
    totalSeconds: seconds,
    videoInstruction: entry?.videoInstruction ?? detector,
    uiElements: entry?.uiElements,
    scoringParams: scoring,
  );
}

SMKitBodyCheckMove _rom(String detector, {String area = BodyArea.mobility}) =>
    SMKitBodyCheckMove(
  category: area,
  exercise: _exercise(
    detector,
    20,
    ScoringParams.targetRom(
      targetRom: ExerciseCatalog.byDetector[detector]?.currentPlatformRomTarget ?? '',
    ),
  ),
);

SMKitBodyCheckMove _reps(
  String detector,
  int target, {
  String area = BodyArea.lowerBody,
}) => SMKitBodyCheckMove(
  category: area,
  exercise: _exercise(detector, 30, ScoringParams.targetReps(targetReps: target)),
);

SMKitBodyCheckMove _hold(String detector, int seconds) => SMKitBodyCheckMove(
  category: BodyArea.balance,
  exercise: _exercise(
    detector,
    seconds + 5,
    ScoringParams.targetTime(targetTime: seconds),
  ),
);

/// A 3-minute check with two moves per area. Change [SMKitBodyCheck.version]
/// whenever the moves or targets change, so old results are not compared.
final demoBodyCheck = SMKitBodyCheck(
  id: 'demo-body-check',
  version: 1,
  name: 'Body check',
  moves: [
    _rom('StandingSideBendLeft'),
    _rom('StandingSideBendRight'),
    _reps('SquatRegular', 10),
    _reps('LungeFront', 10),
    _hold('SingleLegStanceLeft', 15),
    _hold('SingleLegStanceRight', 15),
  ],
);

/// One move's numbers for the summary.
class MoveDetail {
  final String detector;
  /// Share of the target reached, 0 to 100; null when not measured.
  final int? percent;
  final String? detail;

  const MoveDetail(this.detector, this.percent, this.detail);
}

/// Left vs right for a pair of moves such as StandingSideBendLeft/Right.
class SideBalance {
  final String move;
  final int left;
  final int right;

  const SideBalance(this.move, this.left, this.right);

  /// Gap between the sides in points of their target.
  int get gap => (left - right).abs();

  /// The weaker side, or null when the sides are within 10 points.
  String? get weakerSide => gap <= 10 ? null : (left < right ? 'left' : 'right');
}

/// Ready-to-show summary: area scores from [result], plus per-move numbers,
/// left/right balance and pace taken from the native exercise data.
class AssessmentSummary {
  final SMKitBodyCheckResult result;
  final List<MoveDetail> moves;
  final List<SideBalance> sides;

  AssessmentSummary._(this.result, this.moves, this.sides);

  factory AssessmentSummary.from(
    SMKitBodyCheckResult result, {
    bool? romIsPercent,
  }) {
    final romScale = (romIsPercent ?? Platform.isIOS) ? 0.01 : 1.0;
    final moves = <MoveDetail>[];
    for (final move in result.moves) {
      final data = move.data;
      final detector = move.move.detector;
      String? detail;
      if (data != null) {
        final type = move.move.exercise.scoringParams?.type;
        if (type == ScoringType.rom) {
          final peak = data.peakRangeOfMotion;
          final degrees = data.peakRangeOfMotionDegrees;
          detail = [
            if (peak != null) 'peak ${(peak * romScale * 100).round()}% of range',
            if (degrees != null) '${degrees.round()}°',
          ].join(', ');
        } else if (type == ScoringType.reps) {
          final reps = data.repsPerformed?.round() ?? 0;
          final target = move.move.exercise.scoringParams?.targetReps;
          final clean = data.intervalInsights
              ?.where((row) => row.kind == 'rep' && row.form == 'clean')
              .length;
          final seconds = data.exerciseInfo?.totalTime;
          detail = [
            '$reps${target == null ? '' : ' of $target'} reps',
            if (clean != null) '$clean clean',
            if (seconds != null && seconds > 0)
              '${(reps / seconds * 60).round()} per min',
            if (data.heartRatePeak != null) 'peak ${data.heartRatePeak} bpm',
          ].join(', ');
        }
      }
      moves.add(MoveDetail(detector, move.percent, detail));
    }

    final sides = <SideBalance>[];
    for (final left in moves.where((m) => m.detector.endsWith('Left'))) {
      final base = left.detector.substring(0, left.detector.length - 4);
      final right = moves.where((m) => m.detector == '${base}Right').firstOrNull;
      if (left.percent != null && right?.percent != null) {
        sides.add(SideBalance(base, left.percent!, right!.percent!));
      }
    }
    return AssessmentSummary._(result, moves, sides);
  }
}

/// Saves Body check results on the device. A real app would keep them in the
/// user's account so they survive reinstalls.
class BodyCheckStore {
  BodyCheckStore._();
  static final BodyCheckStore instance = BodyCheckStore._();

  final List<SMKitBodyCheckResult> _results = [];
  bool _loaded = false;

  /// Oldest first.
  List<SMKitBodyCheckResult> get results => List.unmodifiable(_results);

  /// Results of one check, oldest first.
  List<SMKitBodyCheckResult> resultsOf(SMKitBodyCheck check) => [
    for (final result in _results)
      if (result.checkId == check.id) result,
  ];

  Future<void> clearCheck(SMKitBodyCheck check) async {
    _results.removeWhere((result) => result.checkId == check.id);
    await _write();
  }

  /// The last saved result of the same check and version as [current].
  SMKitBodyCheckResult? previousFor(SMKitBodyCheckResult current) {
    for (final result in _results.reversed) {
      if (!identical(result, current) && current.isComparableTo(result)) {
        return result;
      }
    }
    return null;
  }

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/body_check_results.json');
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        _results.addAll(
          decoded.whereType<Map>().map(
            (json) => SMKitBodyCheckResult.fromJson(Map<String, dynamic>.from(json)),
          ),
        );
      }
    } catch (error) {
      debugPrint('Could not read Body check results: $error');
    }
  }

  Future<void> add(SMKitBodyCheckResult result) async {
    _results.add(result);
    await _write();
  }

  Future<void> clear() async {
    _results.clear();
    await _write();
  }

  Future<void> _write() async {
    try {
      await (await _file()).writeAsString(
        jsonEncode([for (final result in _results) result.toJson()]),
      );
    } catch (error) {
      debugPrint('Could not save Body check results: $error');
    }
  }
}
