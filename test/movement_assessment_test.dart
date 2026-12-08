import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smkit_ui_flutter_demo_app/movement_assessment.dart';

SMKitExerciseData ex(Map<String, dynamic> json) => SMKitExerciseData.fromJson(json);

/// [seconds] hold-second rows, each fully tracked and in position, with
/// [cleanShare] of every second clean.
List<Map<String, dynamic>> holdRows(int seconds, double cleanShare) => [
  for (var i = 0; i < seconds; i++)
    {
      'kind': 'holdSecond', 'index': i + 1, 'startMs': i * 1000, 'endMs': (i + 1) * 1000,
      'form': cleanShare == 1 ? 'clean' : 'correction',
      'trackedMs': 1000, 'inPositionMs': 1000, 'cleanMs': (1000 * cleanShare).round(),
    },
];

void main() {
  test('workout uses the six functional moves, their targets and high knees', () {
    final exercises = (movementAssessmentWorkout().toJson()['exercises'] as List)
        .cast<Map<String, dynamic>>();
    expect(exercises.map((e) => e['detector']), [
      'JeffersonCurl',
      'StandingSideBendRight',
      'StandingSideBendLeft',
      'SquatRegularOverheadStatic',
      'StandingKneeRaiseRight',
      'StandingKneeRaiseLeft',
      'HighKnees',
    ]);
    final squat = exercises[3]['scoringParams'] as Map;
    expect(squat['type'], 'rom');
    expect(squat['targetRom'], 'HipCreaseDepth');
    expect(squat['scoreFactor'], 0.9);
    expect((exercises[4]['scoringParams'] as Map)['type'], 'time');
    expect((exercises[1]['scoringParams'] as Map)['targetRom'], isNotEmpty);
    for (final e in exercises.take(6)) {
      expect(e['totalSeconds'], 20);
    }
  });

  test('side bend and hold scores (72 and 56)', () {
    // Score 0.4506, peak ROM 0.6503, technique 0.87.
    final cards = MovementAssessmentSummary.fromExercises([
      ex({'exerciseId': 'StandingSideBendRight', 'totalScore': 45.06, 'peakRangeOfMotionScore': 65.03,
        'timeInPosition': 18.0, 'intervalInsights': holdRows(18, 1)}),
      ex({'exerciseId': 'JeffersonCurl', 'peakRangeOfMotionScore': 65.03, 'timeInPosition': 10.0,
        'intervalInsights': holdRows(10, 0.87)}),
    ], romIsPercent: true);
    final jefferson = cards[0];
    final sideBend = cards[1];

    expect(sideBend.finalScore, 72);
    expect(bandOf(sideBend.bandValue), ScoreBand.moderate); // stripe uses raw 0.45
    expect(sideBend.metrics.map((m) => m.title), [
      'Flexibility and core activation',
      'Shoulder-elbow postural control',
      'Time in position',
      'Max ROM',
    ]);
    expect(sideBend.metrics[0].display, '65%'); // max(raw, peak)
    expect(sideBend.metrics[1].display, '45%');
    expect(sideBend.metrics[2].display, '18 sec / 20 sec total');

    expect(jefferson.finalScore, 56);
    expect(jefferson.metrics.last.title, 'Average in-position technique');
    expect(jefferson.metrics.last.display, '87%');
    expect(jefferson.heldSeconds, 10);
    expect(jefferson.timeline, hasLength(10));
    expect(jefferson.timeline.first.mark, IntervalMark.corrected);

    // Not in the summary: shown as not performed.
    expect(cards[2].measured, isFalse);
  });

  test('holds fall back to perfect / held time without per-second rows; Android ROM is 0-1', () {
    final card = MovementAssessmentSummary.fromExercises([
      ex({'exerciseId': 'SquatRegularOverheadStatic', 'peakRangeOfMotionScore': 0.5,
        'timeInPosition': 10.0, 'timeInPositionPerfect': 8.0}),
    ], romIsPercent: false)[3];
    expect(card.finalScore, 40); // 0.5 x 0.8
    expect(card.metrics.first.display, '10 sec / 20 sec total');
  });

  test('side-bend score is 0 without a score', () {
    final card = MovementAssessmentSummary.fromExercises([
      ex({'exerciseId': 'StandingSideBendLeft', 'totalScore': 0}),
    ], romIsPercent: true)[2];
    expect(card.finalScore, 0);
  });

  test('high knees: reps done, clean reps, time per rep and slowing', () {
    final reps = [
      for (var i = 0; i < 12; i++)
        {
          'kind': 'rep', 'index': i + 1,
          'startMs': i == 0 ? 0 : 3000 + (i - 1) * 600, 'endMs': 3000 + i * 600,
          'form': i == 4 ? 'correction' : 'clean', 'feedbackIds': i == 4 ? ['HighKneesLowKnees'] : [],
        },
    ];
    // Make reps 9-12 slower (1.0 s each).
    for (var i = 8; i < 12; i++) {
      reps[i]['startMs'] = (reps[i - 1]['endMs'] as int);
      reps[i]['endMs'] = (reps[i]['startMs'] as int) + 1000;
    }
    final card = MovementAssessmentSummary.fromExercises([
      ex({'exerciseId': 'HighKnees', 'repsPerformed': 12, 'totalTime': 30, 'intervalInsights': reps}),
    ], romIsPercent: true).last;
    expect(card.finalScore, isNull);
    expect(card.reps, 12);
    expect(card.cleanReps, 11);
    expect(card.correctedReps, 1);
    expect(card.slowFromRep, 9);
    expect(card.metrics.first.display, '12');
    expect(card.metrics.map((m) => m.title), contains('Pace'));
    expect(card.timeline[4].description, 'Form correction · High Knees Low Knees');
  });
}
