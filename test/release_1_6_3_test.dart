import 'package:flutter/material.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smkit_ui_flutter_demo_app/WorkoutResultScreen.dart';
import 'package:smkit_ui_flutter_demo_app/body_check.dart';
import 'package:smkit_ui_flutter_demo_app/demo_settings.dart';
import 'package:smkit_ui_flutter_demo_app/live_controls.dart';

void main() {
  test('new UI settings reach SMKitConfig', () {
    final settings = DemoSettings()
      ..enableSmartHeartRateRest = true
      ..heartRateProfileAge = 40
      ..propagateExerciseSwitches = true
      ..enableVisualFeedbacks = true
      ..enableOutdoorChairSwapSuggestion = true
      ..placeCoachLine = DemoPlaceCoachLine.off
      ..forcedEnvironment = DemoForcedEnvironment.outdoor
      ..enableReplayIntegrity = true
      ..colorTheme = SMKitColorTheme.ocean;
    final json = settings.smkitConfig.toJson();
    expect(json['enableSmartHeartRateRest'], isTrue);
    expect(json['heartRateProfile'], {'age': 40});
    expect(json['propagateExerciseSwitches'], isTrue);
    expect(json['enableVisualFeedbacks'], isTrue);
    expect(json['enableOutdoorChairSwapSuggestion'], isTrue);
    expect(json['enablePlaceCoachLine'], isFalse);
    expect(json['forcedEnvironmentForTesting'], 'outdoor');
    expect(json['enableReplayIntegrity'], isTrue);
    expect(json['colorTheme'], 'ocean');
    expect(settings.colorTheme.hexColor, '#7FD8F5');

    final defaults = DemoSettings().smkitConfig.toJson();
    expect(defaults.containsKey('enablePlaceCoachLine'), isFalse);
    expect(defaults['forcedEnvironmentForTesting'], '');
  });

  test('simulated heart rate climbs and falls within a realistic range', () {
    expect(LiveControlRunner.simulatedBpm(Duration.zero), 95);
    expect(LiveControlRunner.simulatedBpm(const Duration(minutes: 1)), 165);
    expect(LiveControlRunner.simulatedBpm(const Duration(minutes: 2)), 95);
  });

  test('demo Body check gives every move a target and scores a summary', () {
    expect(demoBodyCheck.categories, [
      BodyArea.mobility,
      BodyArea.lowerBody,
      BodyArea.balance,
    ]);
    final exercises =
        demoBodyCheck.toAssessment().toJson()['exercises'] as List;
    for (final exercise in exercises.cast<Map<String, dynamic>>()) {
      expect(exercise['scoringParams'], isNotNull, reason: exercise['detector']);
    }

    final result = demoBodyCheck.result([
      SMKitExerciseData.fromJson({'exerciseId': 'StandingSideBendLeft', 'peakRangeOfMotionScore': 0.6}),
      SMKitExerciseData.fromJson({'exerciseId': 'StandingSideBendRight', 'peakRangeOfMotionScore': 0.64}),
      SMKitExerciseData.fromJson({'exerciseId': 'SquatRegular', 'repsPerformed': 10}),
      SMKitExerciseData.fromJson({'exerciseId': 'LungeFront', 'repsPerformed': 9}),
      SMKitExerciseData.fromJson({'exerciseId': 'SingleLegStanceLeft', 'timeInPosition': 12}),
      SMKitExerciseData.fromJson({'exerciseId': 'SingleLegStanceRight', 'timeInPosition': 11.4}),
    ], romIsPercent: false);
    expect(result.percent(BodyArea.mobility), 62);
    expect(result.percent(BodyArea.lowerBody), 95);
    expect(result.percent(BodyArea.balance), 78);
    expect(result.focusCategory, BodyArea.mobility);
    expect(result.strengthCategory, BodyArea.lowerBody);
  });

  testWidgets('result screen shows 1.6.3 summary fields', (tester) async {
    final summary = SMCustomWorkoutData.fromJson({
      'sessionId': 's1',
      'totalScore': 81,
      'environment': {'environment': 'outdoor', 'confidence': 0.9},
      'suggestions': [
        {'type': 'no_floor_outdoor', 'outcome': 'accepted', 'selected_option': 'switch'},
      ],
      'heartRateSummary': {'minBpm': 95, 'maxBpm': 160, 'averageBpm': 128.0, 'coveredMs': 60000, 'unknownMs': 0},
      'exercises': [
        {
          'summaryTitle': 'Squats',
          'switchedToDetector': 'StandingObliqueCrunches',
          'originalDetector': 'Crunches',
          'modificationSource': 'environment_suggestion',
          'heartRateAvg': 130,
          'summaryBreakdown': {
            'performance': {'performance_score': 80, 'type': 'reps', 'performed_reps': 8, 'target_reps': 10},
          },
          'intervalInsights': [
            {'kind': 'rep', 'index': 1, 'startMs': 0, 'endMs': 1500, 'form': 'clean', 'feedbackIds': []},
            {'kind': 'rep', 'index': 2, 'startMs': 1500, 'endMs': 3000, 'form': 'correction', 'feedbackIds': ['SquatKneesIn']},
          ],
        },
      ],
    });
    await tester.pumpWidget(
      MaterialApp(home: WorkoutResultScreen(workoutResult: summary)),
    );
    expect(find.text('Session score: 81'), findsOneWidget);
    expect(find.textContaining('Environment: outdoor (90% confident)'), findsOneWidget);
    expect(find.textContaining('no_floor_outdoor: accepted (switch)'), findsOneWidget);
    expect(find.textContaining('Min / avg / max: 95 / 128 / 160 bpm'), findsOneWidget);
    expect(find.textContaining('Switched: Crunches → StandingObliqueCrunches'), findsOneWidget);
    expect(find.textContaining('Performance 80: reps 8 of 10'), findsOneWidget);
    expect(find.textContaining('Per rep: 2 rows, 1 clean'), findsOneWidget);
  });
}
