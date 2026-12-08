import 'package:flutter_test/flutter_test.dart';
import 'package:smkit_ui_flutter_demo_app/FeatureExamplesScreen.dart';

Map<String, dynamic> _exercise(String title) {
  final example = FeatureExample.all.firstWhere((e) => e.title == title);
  final json = example.build().toJson();
  return (json['exercises'] as List).single as Map<String, dynamic>;
}

void main() {
  test('every example builds a workout with an id', () {
    for (final example in FeatureExample.all) {
      final json = example.build().toJson();
      expect(json['id'], isNotEmpty, reason: example.title);
      expect(json['exercises'], isNotEmpty, reason: example.title);
    }
  });

  test('1.6.3 exercise options reach the payload', () {
    List<Map<String, dynamic>> exercises(String title) =>
        (FeatureExample.all
                    .firstWhere((e) => e.title == title)
                    .build()
                    .toJson()['exercises']
                as List)
            .cast<Map<String, dynamic>>();

    final swaps = exercises('Outdoor swap policies');
    expect(swaps[0]['floorSwapPolicy'], 'StandingObliqueCrunches');
    expect(swaps[1]['floorSwapPolicy'], 'keep');
    final outdoor = FeatureExample.all
        .firstWhere((e) => e.title == 'Outdoor swap policies')
        .config!
        .toJson();
    expect(outdoor['forcedEnvironmentForTesting'], 'outdoor');
    expect(outdoor['enableOutdoorFloorSwapSuggestion'], isTrue);

    final rest = exercises('Heart-rate recovery rest')[1];
    expect(rest['detector'], 'Rest');
    expect(rest['measureHeartRateRecovery'], isTrue);
    expect(
      exercises('Visual feedback arrows').single['enableVisualFeedbacks'],
      isTrue,
    );
  });

  test('mobility flow sends a hold block and a rep block', () {
    final exercise = _exercise('Mobility Flow');
    expect(exercise['detector'], 'MobilityFlow');
    final blocks = exercise['mobilityFlowConfig']['blocks'] as List;
    expect(blocks[0], containsPair('secondsPerRep', 10));
    expect(blocks[1]['mobilityRepConfig'], {'targetReps': 3});
  });

  test(
    'combination, quick motion and instruction timing reach the payload',
    () {
      expect(_exercise('Combination (Combo04)')['combinationOptions'], {
        'firstReps': 2,
        'secondReps': 1,
        'fixedSide': 'left',
      });
      expect(_exercise('Quick motion')['quickMotionParams'], isNotNull);
      final timed = _exercise('Instruction-rep timing and pace');
      expect(timed['paceLimitEnabled'], isTrue);
      expect(timed['positionExitVocalsEnabled'], isFalse);
      expect(timed['instructionRepTiming']['segments'], hasLength(2));
      expect(_exercise('Mobility reps')['mobilityRepConfig'], {
        'targetReps': 6,
      });
    },
  );

  test(
    'mobility flow cue, stretch positions and section sound reach the payload',
    () {
      final quiet = _exercise('Mobility Flow without the 5-second cue');
      expect(quiet['mobilityFlowConfig']['fiveSecondsLeftCueEnabled'], isFalse);
      final stretch = _exercise('Stretch set with alternating positions');
      expect(stretch['stretchSetConfig']['positionDetectors'], [
        'LumbarCamelSeated',
        'LumbarCatSeated',
      ]);
      expect(stretch['stretchSetConfig']['repetitions'], greaterThan(1));
      final titled = _exercise('Section title with a custom sound');
      expect(
        titled['displayContext']['sectionTitleSoundKey'],
        highKneesSoundUrl,
      );
      expect(titled['displayContext']['group']['kind'], 'block');
    },
  );
}
