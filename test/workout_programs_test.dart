import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smkit_ui_flutter_demo_app/workout_programs.dart';

List<String> sequence(SMKitWorkout workout) {
  final stations = workout.toJson()['exercises'] as List;
  return [
    for (final station in stations)
      [
        station['detector'],
        if (station['mobilityRepConfig'] != null)
          "${station['mobilityRepConfig']['targetReps']} mobility reps"
        else if (station['targetReps'] != null)
          "${station['targetReps']} reps"
        else
          "${station['totalSeconds']}s",
      ].join(' '),
  ];
}

void main() {
  test('Program 1 runs straight sets with rest and ends on the plank', () {
    expect(sequence(program1()), [
      'JumpingJacks 30s',
      'Rest 20s',
      for (final work in [
        'SquatRegular 12 reps',
        'PushupRegular 8 reps',
        'LungeFrontLeft 8 reps',
        'LungeFrontRight 8 reps',
      ])
        for (var set = 0; set < 3; set++) ...[work, 'Rest 30s'],
      'PlankLowStatic 30s',
    ]);
  });

  test('Program 2 alternates warm-up, circuit and cooldown stations', () {
    expect(sequence(program2()), [
      'JumpingJacks 30s',
      'AlternateWindmillToeTouch 30s',
      'JumpingJacks 30s',
      'AlternateWindmillToeTouch 30s',
      'AnkleMobilityLeft 5 mobility reps',
      'AnkleMobilityRight 5 mobility reps',
      for (var round = 0; round < 3; round++) ...[
        'SquatRegular 30s',
        'Rest 20s',
        'PushupRegular 30s',
        'Rest 20s',
        'LungeFrontLeft 30s',
        'Rest 20s',
        'LungeFrontRight 30s',
        'Rest 20s',
      ],
      'DownwardDogStretch 5 mobility reps',
      'Rest 20s',
      'HappyBaby 5 mobility reps',
      'Rest 20s',
      'HamstringMobility 5 mobility reps',
      'Rest 20s',
      'DownwardDogStretch 5 mobility reps',
      'Rest 20s',
      'HappyBaby 5 mobility reps',
      'Rest 20s',
      'HamstringMobility 5 mobility reps',
    ]);
  });
}
