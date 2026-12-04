import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

import 'exercise_catalog.dart';

const _strengthExercises = [
  'SquatRegular',
  'PushupRegular',
  'LungeFrontLeft',
  'LungeFrontRight',
];

/// Straight sets: finish all three sets of one movement before moving on.
SMKitWorkout program1() => SMKitWorkout(
  id: 'demo-program-1',
  name: 'Program 1',
  exercises: [
    _timed('JumpingJacks', 30),
    _rest(20),
    for (final detector in _strengthExercises)
      for (var set = 0; set < 3; set++) ...[
        SMKitExercise(
          detector: detector,
          prettyName: _names[detector],
          videoInstruction: detector,
          // The native JSON initializer requires a duration for regular
          // exercises. Zero leaves the rep target as the completion condition.
          totalSeconds: 0,
          targetReps: detector == 'SquatRegular' ? 12 : 8,
          uiElements: const [SMKitUIElement.repsCounter],
        ),
        _rest(30),
      ],
    _timed('PlankLowStatic', 30),
  ],
);

/// Repeat each list in order. Rest after each circuit station and between
/// cooldown movements, including the transition to the second cooldown round.
SMKitWorkout program2() => SMKitWorkout(
  id: 'demo-program-2',
  name: 'Program 2',
  exercises: [
    for (var round = 0; round < 2; round++) ...[
      _timed('JumpingJacks', 30, title: round == 0 ? 'Warm up' : null),
      _timed('AlternateWindmillToeTouch', 30),
    ],
    _mobility('AnkleMobilityLeft'),
    _mobility('AnkleMobilityRight'),
    for (var round = 1; round <= 3; round++)
      for (final detector in _strengthExercises) ...[
        _timed(
          detector,
          30,
          title: detector == 'SquatRegular' ? 'Circuit · Round $round' : null,
        ),
        _rest(20),
      ],
    for (var round = 1; round <= 2; round++)
      for (final detector in [
        'DownwardDogStretch',
        'HappyBaby',
        'HamstringMobility',
      ]) ...[
        _mobility(
          detector,
          title: detector == 'DownwardDogStretch'
              ? 'Cooldown · Round $round'
              : null,
        ),
        if (round < 2 || detector != 'HamstringMobility') _rest(20),
      ],
  ],
);

const _names = {
  'JumpingJacks': 'Jumping Jacks',
  'AlternateWindmillToeTouch': 'Alternating Windmill Toe Touch',
  'AnkleMobilityLeft': 'Left Ankle Mobility',
  'AnkleMobilityRight': 'Right Ankle Mobility',
  'SquatRegular': 'Squats',
  'PushupRegular': 'Push-ups',
  'LungeFrontLeft': 'Left Front Lunge',
  'LungeFrontRight': 'Right Front Lunge',
  'PlankLowStatic': 'Low Plank',
  'DownwardDogStretch': 'Downward Dog Stretch',
  'HappyBaby': 'Happy Baby',
  'HamstringMobility': 'Hamstring Mobility',
};

SMKitExercise _timed(String detector, int seconds, {String? title}) =>
    SMKitExercise(
      detector: detector,
      prettyName: _names[detector],
      videoInstruction: detector,
      totalSeconds: seconds,
      uiElements: ExerciseCatalog.byDetector[detector]!.uiElements,
      displayContext: title == null
          ? null
          : SMKitExerciseDisplayContext(sectionTitle: title),
    );

SMKitExercise _mobility(String detector, {String? title}) => SMKitExercise(
  detector: detector,
  prettyName: _names[detector],
  videoInstruction: detector,
  mobilityRepConfig: const SMKitMobilityRepConfig(targetReps: 5),
  uiElements: const [SMKitUIElement.repsCounter],
  displayContext: title == null
      ? null
      : SMKitExerciseDisplayContext(sectionTitle: title),
);

SMKitExercise _rest(int seconds) => SMKitExercise(
  detector: 'Rest',
  prettyName: 'Rest',
  totalSeconds: seconds,
  uiElements: const [SMKitUIElement.timer],
);
