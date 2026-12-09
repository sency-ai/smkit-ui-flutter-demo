import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smkit_ui_flutter_demo_app/ScoredBodyCheckScreen.dart';
import 'package:smkit_ui_flutter_demo_app/scored_body_check.dart';

/// [count] hold seconds, each [inPositionMs] in position with [cleanMs] of it clean.
List<Map<String, dynamic>> holdRows(int count, int inPositionMs, int cleanMs) => [
      for (var i = 0; i < count; i++)
        {
          'kind': 'holdSecond', 'index': i + 1, 'startMs': i * 1000, 'endMs': (i + 1) * 1000,
          'form': cleanMs >= inPositionMs ? 'clean' : 'correction',
          'feedbackIds': cleanMs >= inPositionMs ? <String>[] : ['KneesInward'],
          'trackedMs': 1000, 'inPositionMs': inPositionMs, 'cleanMs': cleanMs,
        },
    ];

Map<String, dynamic> exercise(String id, Map<String, dynamic> extra) =>
    {'exerciseId': id, 'startTime': '2026-11-26T10:00:00', 'totalTime': 30, ...extra};

Map<String, dynamic> summaryJson() => {
      'sessionId': 's',
      'totalTime': 245,
      'startTime': '2026-11-26T10:00:00',
      'exercises': [
        // 20 s held, 90% clean: 55% ROM × 0.9 = 49.
        exercise('JeffersonCurl', {'peakRangeOfMotionScore': 55, 'intervalInsights': holdRows(20, 1000, 900)}),
        // Side bends show the SDK score as score / 2 + 50.
        exercise('StandingSideBendLeft', {'totalScore': 60, 'peakRangeOfMotionScore': 61, 'timeInPosition': 25}),
        exercise('StandingSideBendRight', {'totalScore': 70, 'peakRangeOfMotionScore': 72, 'timeInPosition': 25}),
        // No per-second record: technique is perfect / held time (14 / 28) → 96% × 0.5 = 48.
        exercise('SquatRegularOverheadStatic',
            {'peakRangeOfMotionScore': 96, 'timeInPosition': 28, 'timeInPositionPerfect': 14}),
        exercise('StandingKneeRaiseLeft', {'peakRangeOfMotionScore': 80, 'intervalInsights': holdRows(30, 1000, 1000)}),
        exercise('StandingKneeRaiseRight', {'peakRangeOfMotionScore': 70, 'intervalInsights': holdRows(30, 1000, 500)}),
        exercise('HighKnees', {
          'repsPerformed': 27,
          'configuredScore': {'componentOutputs': {'speedScore': 0.88}, 'originalScores': {}},
          'intervalInsights': [
            {'kind': 'rep', 'index': 1, 'startMs': 0, 'endMs': 900, 'form': 'clean', 'feedbackIds': <String>[]},
            {'kind': 'rep', 'index': 2, 'startMs': 900, 'endMs': 1700, 'form': 'correction', 'feedbackIds': ['HighKneesLowKnees']},
          ],
        }),
      ],
    };

ScoredBodyCheckReport report([Map<String, dynamic>? json]) =>
    scoredBodyCheckReport(SMCustomWorkoutData.fromJson(json ?? summaryJson()))!;

void main() {
  test('runs six holds and high knees as a floor workout', () {
    final rows = scoredBodyCheckWorkout(withScoringParams: true).exercises.map((e) => [
          e.detector, e.totalSeconds, e.phonePosition, e.scoringParams?.type, e.scoringParams?.scoreFactor,
          e.scoringParams?.targetTime, e.scoringParams?.targetReps, e.scoringParams?.targetRom,
          e.shortIntro, e.exerciseIntro,
        ]);
    const floor = SMKitPhonePosition.floor;
    expect(rows, [
      ['StandingSideBendRight', 20, floor, ScoringType.rom, 0.5, 20, null, 'StandingSideBendLateralTorsoFlex', null, null],
      ['StandingSideBendLeft', 20, floor, ScoringType.rom, 0.5, 20, null, 'StandingSideBendLateralTorsoFlex', true, 'StandingSideBendLeftShortintro'],
      ['JeffersonCurl', 20, floor, ScoringType.rom, 0.5, 20, null, 'JeffersonCurlHandsReach', null, null],
      ['SquatRegularOverheadStatic', 20, floor, ScoringType.rom, 0.9, 20, null, 'HipCreaseDepth', null, null],
      ['StandingKneeRaiseRight', 20, floor, ScoringType.time, 0.5, 20, null, null, null, null],
      ['StandingKneeRaiseLeft', 20, floor, ScoringType.time, 0.5, 20, null, null, true, 'StandingKneeRaiseLeftShortintro'],
      ['HighKnees', 20, floor, ScoringType.reps, 0.8, null, 20, null, null, null],
    ]);
    final exercises = scoredBodyCheckWorkout().exercises;
    expect(exercises.every((e) => e.adaptiveRomFeedbackEnabled == false && e.enableGuidanceModeSuggestion == false), isTrue);
  });

  test('sends scoring params on iOS only, since Android rejects them in a workout', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final android = scoredBodyCheckWorkout().exercises;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final ios = scoredBodyCheckWorkout().exercises;
    debugDefaultTargetPlatformOverride = null;
    expect(android.every((e) => e.scoringParams == null), isTrue);
    expect(ios.every((e) => e.scoringParams != null), isTrue);
    expect(android.map((e) => e.detector), ios.map((e) => e.detector));
  });

  test('moves are scored by hold, side-bend and speed rules', () {
    final moves = {for (final m in report().moves) m.move.detector: m};
    final jefferson = moves['JeffersonCurl']!;
    expect([jefferson.headlineTitle, jefferson.score, jefferson.headline], ['Final score', 49, '49%']);
    expect(jefferson.metrics.map((m) => [m.title, m.display]), [
      ['Time in position', '20 sec / 30 sec total'],
      ['Max ROM', '55%'],
      ['Average in-position technique', '90%'],
    ]);
    expect(moves['StandingSideBendLeft']!.score, 80);
    expect(moves['StandingSideBendRight']!.score, 85);
    expect(moves['StandingSideBendLeft']!.metrics.map((m) => [m.title, m.display]), [
      ['Flexibility and core activation', '61%'],
      ['Shoulder-elbow postural control', '60%'],
      ['Time in position', '25 sec / 30 sec total'],
      ['Max ROM', '61%'],
    ]);
    expect(moves['SquatRegularOverheadStatic']!.score, 48);
    expect(moves['StandingKneeRaiseLeft']!.score, 80);
    expect(moves['StandingKneeRaiseRight']!.score, 35);
    final knees = moves['HighKnees']!;
    expect([knees.headlineTitle, knees.score, knees.reps], ['Speed score', 88, 27]);
    expect(knees.metrics.map((m) => [m.title, m.display]), [['Repetitions', '27']]);
  });

  test('the summary becomes a body score, categories and timelines', () {
    final r = report();
    expect([r.bodyScore, r.minutes, r.movesPerformed], [66, 4, 7]);
    expect(r.headline, 'Strong cardio. Lower body is the one to work on.');
    expect(r.categories.map((c) => [c.category, c.score, c.measured, c.isGoal, c.isStrength, c.sideGap?.weakerSide, c.sideGap?.points]), [
      ['Mobility', 71, true, false, false, 'left', 5],
      ['Lower body', 48, true, true, false, null, null],
      ['Balance', 58, true, false, false, 'right', 45],
      ['Cardio', 88, true, false, true, null, null],
    ]);
    final knee = r.moves.firstWhere((m) => m.move.detector == 'StandingKneeRaiseRight');
    expect(knee.timelineTitle, 'Hold timeline · seconds');
    final first = knee.timeline.first;
    expect([first.mark, first.fill, first.title, first.status, first.form, first.timing], [
      TimelineMarkKind.corrected, 1.0, 'Hold second 1', 'In position',
      'Form correction · Knees Inward', '1.00 s in position of 1.00 s',
    ]);
    final knees = r.moves.firstWhere((m) => m.move.detector == 'HighKnees');
    expect(knees.timeline.map((m) => [m.title, m.mark, m.timing]), [
      ['Rep 1', TimelineMarkKind.clean, ''],
      ['Rep 2', TimelineMarkKind.corrected, '0.80 s since previous rep'],
    ]);
  });

  test('skipped moves and holds under 2 s are not performed', () {
    final json = summaryJson();
    json['exercises'] = [
      for (final e in json['exercises'] as List)
        if ((e as Map)['exerciseId'] != 'HighKnees')
          e['exerciseId'] == 'StandingKneeRaiseLeft' ? {...e, 'intervalInsights': holdRows(1, 1000, 1000)} : e,
    ];
    final r = report(json);
    final left = r.moves.firstWhere((m) => m.move.detector == 'StandingKneeRaiseLeft');
    expect([left.performed, left.headlineTitle, left.headline, left.score], [false, 'Not performed', '—', 0]);
    expect(left.metrics.map((m) => m.id), ['TimeInPosition', 'MaxROM']);
    expect(r.moves.firstWhere((m) => m.move.detector == 'HighKnees').performed, isFalse);
    expect(r.movesPerformed, 5);
    final cardio = r.categories.firstWhere((c) => c.category == 'Cardio');
    expect([cardio.measured, cardio.isGoal], [false, false]);
  });

  test('a run that ended before any move still gets a report', () {
    final empty = SMCustomWorkoutData.fromJson({'exercises': []});
    expect(scoredBodyCheckReport(empty), isNull);
    final report = scoredBodyCheckReport(empty, allowEmpty: true)!;
    expect(report.movesPerformed, 0);
    expect(report.bodyScore, 0);
    expect(report.moves.every((m) => !m.performed && m.headline == '—'), isTrue);
    expect(report.headline, 'No moves were tracked. Try the Body check again.');
  });

  test('other summaries are not scored Body checks', () {
    expect(
      scoredBodyCheckReport(SMCustomWorkoutData.fromJson({'exercises': [exercise('PushupRegular', {})]})),
      isNull,
    );
  });

  testWidgets('the summary view shows the score, categories, cards and a timeline', (tester) async {
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: ScoredBodyCheckSummaryView(report: report(), onDone: () {}),
    ));
    expect(find.text('Your starting point'), findsOneWidget);
    expect(find.text('66'), findsOneWidget);
    expect(find.text('Strong cardio. Lower body is the one to work on.'), findsOneWidget);
    expect(find.text('Your goal'), findsOneWidget);
    expect(find.text('Your strength'), findsOneWidget);
    expect(find.text('Jefferson Curl'), findsOneWidget);
    expect(find.text('Average in-position technique'), findsWidgets);
    expect(find.text('Speed score'.toUpperCase()), findsNothing);
    expect(find.text('Cardio · Speed score'), findsOneWidget);
    expect(find.text('Repetitions'), findsOneWidget);
    expect(find.text('HOLD TIMELINE · SECONDS'), findsWidgets);
    expect(find.text('REP TIMELINE'), findsOneWidget);
  });
}
