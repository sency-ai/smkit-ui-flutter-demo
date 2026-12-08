# [smkit-ui-flutter-demo](https://github.com/sency-ai/smkit-sdk)

This demo uses the `flutter_smkit_ui` `1.6.3` release.

Native versions used by the Flutter SDK:
- iOS: `SMKitUI` / `SMKit` `2.7.6` (iOS 16+)
- Android: `com.sency.smkitui:smkitui` / `com.sency.smkit:smkit` / `com.sency.smbase.nativeclient:smbase-native-client` `2.0.3` (Android 7.0 / API 24+)

The app mirrors the native iOS demo structure with a Settings screen, a Build Workout flow, assessment examples, custom assessment examples, workout-from-program examples, feature examples, a Body check, SDK tools, live workout controls and an event log.

## Table of Contents

1. [Installation](#installation)
2. [Setup](#setup)
3. [Configure](#configure)
4. [Start](#start)
5. [UI Customization and Phone Calibration](#ui-customization-and-phone-calibration)
6. [Excluding Feedback](#excluding-feedback)
7. [Setting Text Language](#setting-text-language)
8. [Setting Pause Types](#setting-pause-types)
9. [Advanced Configuration](#advanced-configuration)
10. [Exercise and Workout Options](#exercise-and-workout-options)
11. [Feature Examples](#feature-examples)
12. [Results and Summaries](#results-and-summaries)
13. [Body Check](#body-check)
14. [Live Controls and Events](#live-controls-and-events)
15. [SDK Tools](#sdk-tools)
16. [Platform Notes](#platform-notes)

## Installation

Add the Flutter package to your app:

```yaml
dependencies:
  flutter_smkit_ui: 1.6.3
```

Run:

```sh
cp .env.example .env
flutter pub get
```

Enter your auth key in the app or set `API_PUBLIC_KEY` in `.env`. The `.env` file is ignored by Git but is required as a Flutter asset for local builds.

## Setup

- [Android Setup](docs/android-setup.md)
- [iOS Setup](docs/ios-setup.md)
- [Voices and section title vocals](docs/custom-vocals.md)

The native setup must include camera permissions and the platform-specific dependency setup described in those guides.

The demo resolves Flutter 1.6.3 from pub.dev, Android 2.0.3 from the Sency artifact repository, and iOS 2.7.6 through CocoaPods.

## Configure

Configure SMKitUI as early as possible, usually on app launch:

```dart
final smkit = SmkitUiFlutterPlugin();

await smkit.configure(
  key: 'YOUR_AUTH_KEY',
  customerCode: 'YOUR_CUSTOMER_CODE', // optional, for customer assets
  includesHighlights: false,
);
```

To reduce wait time, call `configure` before the user starts an assessment or workout.

`configure` also chooses how models load. These options are read only by `configure`, so the demo's UI Settings › Configure section applies them on the next launch or when you tap Reconfigure SDK:

```dart
await smkit.configure(
  key: 'YOUR_AUTH_KEY',
  poseModelChoice: SmKitPoseModelChoice.adaptiveChoice, // Android only
  // iOS only: Android rejects non-default values for these two.
  includesObjectDetectionFeedbacks: true,
  modelDownloadPolicy: SMKitModelDownloadPolicy.immediateFallback,
);
```

**Important:** SMKitUI will not start a session until `configure` succeeds.
In the app, `CUSTOMER_CODE` can be supplied in `.env`. UI Settings includes
configure-time voice choices, coaching frequency, diagnostics, and model preload
controls. The result screen shows exercise timing, position-rep data, assessment
insights and the 1.6.3 summary data (see [Results and Summaries](#results-and-summaries))
when the native SDK returns them. The guidance picker intentionally keeps
its existing detector catalog for this release.

## Start

The demo includes examples for the main SDK entry points:

- [Start Assessment](docs/startAssessment.md)
- [Start Custom Workout](docs/startCustomWorkout.md)
- [Start Customized Assessment](docs/startCustomizedAssessment.md)
- Workout From Program, implemented in [lib/main.dart](lib/main.dart)
- Build Workout, implemented in [lib/WorkoutBuilderScreen.dart](lib/WorkoutBuilderScreen.dart)
- Feature Examples, implemented in [lib/FeatureExamplesScreen.dart](lib/FeatureExamplesScreen.dart)
- Body Check, implemented in [lib/BodyCheckScreen.dart](lib/BodyCheckScreen.dart) and [lib/body_check.dart](lib/body_check.dart)

### Start Assessment

```dart
await smkit.startAssessment(
  type: AssessmentTypes.fitness,
  showSummary: true,
  modifications: {
    'primaryColor': '#4CAF50',
    'phoneCalibration': {'enabled': true},
  },
  onHandle: handleSmkitEvent,
);
```

### Start a Custom Workout

```dart
final workout = SMKitWorkout(
  id: 'demo-workout',
  name: 'Demo Workout',
  workoutIntro: null,
  exercises: [
    SMKitExercise(
      prettyName: 'Squat Regular',
      totalSeconds: 30,
      videoInstruction: 'SquatRegularInstructionVideo',
      uiElements: const [
        SMKitUIElement.timer,
        SMKitUIElement.repsCounter,
        SMKitUIElement.gaugeOfMotion,
      ],
      detector: 'SquatRegular',
    ),
  ],
);

await smkit.startCustomizedWorkout(
  workout: workout,
  modifications: {
    'phoneCalibration': {'enabled': true},
  },
  onHandle: handleSmkitEvent,
);
```

## UI Customization and Phone Calibration

Use the `modifications` map when starting a session to customize simple UI values and phone calibration:

```dart
final modifications = {
  'primaryColor': '#4CAF50',
  'phoneCalibration': {
    'enabled': true,
  },
  'showProgressBar': true,
  'showCounters': true,
};
```

The demo keeps these values in `DemoSettings` and applies them to assessments, custom workouts, custom assessments, and workout-from-program sessions.

## Excluding Feedback

You can exclude feedback from the in-session UI:

```dart
await smkit.setFeedbacksUiToExclude(
  feedbacks: ['PushupKneesOnFloor'],
);
```

On iOS you can also stop the SDK from detecting a feedback at all. The demo's UI Settings screen has an "Excluded feedbacks" field for this:

```dart
await smkit.setExcludedFeedbacks(
  feedbacks: ['PushupKneesOnFloor'],
);
```

Platform note: `setExcludedFeedbacks` is iOS-only. `setFeedbacksUiToExclude` works on both platforms.

## Setting Text Language

Set session text and phone calibration text before starting a session:

```dart
await smkit.setSessionLanguage(language: SMKitLanguage.english);
await smkit.setPhoneCalibrationLanguage(language: SMKitLanguage.english);
```

The SDK supports English, Hebrew and Mandarin (`SMKitLanguage.mandarin`).

## Setting Pause Types

Choose the pause dialog buttons before a session starts:

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    pauseTypes: [
      SMKitPauseType.resume,
      SMKitPauseType.skip,
      SMKitPauseType.quit,
    ],
  ),
);
```

## Advanced Configuration

Set advanced SDK behavior before starting a session. The demo exposes these controls in the UI Settings screen.

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    enableIntelligenceRest: true,
    enableHeartRateRest: true,
    heartRateRestThreshold: 160,
    allowAudioMixing: true,
    showExternalAudioControl: true,
    playPhoneCalibrationAudio: true,
    playBodyCalibrationAudio: true,
    enableButtonTutorial: true,
    enableWatchCompanion: true,
    startTimerOnFirstActivity: true,
    enablePhoneMovementCountPrevention: true,
    enableVariationMismatchFeedback: true,
    workoutContinuationTimerDuration: 8,
    colorTheme: SMKitColorTheme.ocean, // also blue, green, purple, orange, silver, gold, pink
    instructionVideoConfig: InstructionVideoConfig(
      displayMode: InstructionVideoDisplayMode.mediumCycle,
      mediumSizeCycles: 3,
    ),
    skeletonConfig: SkeletonConfig(
      hidden: false,
      preset: SkeletonPreset.neonGlow,
      connectionStyle: SkeletonConnectionStyle.solid,
      jointShape: SkeletonJointShape.circle,
      dotsOpacity: 1,
      connectionsOpacity: 0.8,
    ),
    useDefaultGuidanceMode: true,
    guidanceDebugLogging: false,
  ),
);
```

### Android Guidance Config

Android also supports an optional native config string:

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    androidConfigString: 'key=value',
  ),
);
```

### Mobility Flow and Holds

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    mobilityFlowVoice: SMKitVoice.female1,
    mobilityFlowHoldIndicatorStyle: MobilityFlowHoldIndicatorStyle.liquidGlass,
    holdPositionSoundEnabled: true,
    positionExitVocalsEnabled: false,
    // iOS only; Android rejects setConfig when these are present.
    enablePerExerciseBodyCalibration: true,
    showAllSkeletonKeypoints: true,
  ),
);
```

On Android, the voice, hold sound and position-exit vocals take effect after `configure` runs again.

### Object Detection and Rowing (iOS)

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    // Body calibration waits until it sees each required object class.
    enableBodyCalibrationObjectDetection: true,
    bodyCalibrationRequiredObjectClasses: ['YOUR_OBJECT_CLASS'],
    enableObjectDetectionFeedbacks: true,
    showRowingPhoneCalibration: true,
  ),
);
```

The demo's "Object detection feedbacks" switch sets both `enableObjectDetectionFeedbacks` and configure's `includesObjectDetectionFeedbacks`. Android rejects `setConfig` when the object-detection keys are present, so the demo sends them only on iOS.

### Heart Rate

Heart-rate features need live samples from the host app, for example from a
wearable. UI Settings › Heart Rate can simulate one (see
[Live Controls and Events](#live-controls-and-events)).

```dart
await smkit.updateLiveHeartRate(128); // each new sample
await smkit.setConfig(
  config: const SMKitConfig(
    enableHeartRateRest: true,        // suggest rest above the threshold
    heartRateRestThreshold: 160,
    enableSmartHeartRateRest: true,   // only after a sustained high zone
    enableHeartRateRecoveryRest: true, // end the rest once the user recovers
    heartRateProfile: SMKitHeartRateProfile(age: 40, restingHeartRate: 60),
    heartRateZoneLowerBpm: [100, 120, 140, 160, 180], // optional, else from the profile
  ),
);
await smkit.clearLiveHeartRate(); // when the session ends
```

Summaries then carry `heartRateSummary` per workout and per exercise (see
[Results and Summaries](#results-and-summaries)).

### Exercise Switches and Coaching

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    propagateExerciseSwitches: true,     // a user's switch also changes later sets
    propagateHostExerciseSwitches: true, // same for switches the host requests
    adaptiveCorrectionEasing: true,      // speak a repeated correction less often
    adaptiveCorrectionEasingExemptFeedbacks: ['SquatKneesIn'],
    enableVisualFeedbacks: true,         // correction arrows on the skeleton
  ),
);
```

### Environment and Outdoor Swaps

The SDK can classify the room as indoor or outdoor. Outdoors, it can suggest
replacing exercises that need a chair, the floor or a wall.

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    enableEnvironmentClassification: true,
    enableOutdoorChairSwapSuggestion: true,
    enableOutdoorFloorSwapSuggestion: true,
    enableOutdoorWallSwapSuggestion: true,
    enableLightingHints: true,
    enablePlaceCoachLine: true, // leave null to follow classification
    forcedEnvironmentForTesting: 'outdoor', // testing only; '' clears it
  ),
);
```

Each exercise can say what an accepted swap does to it; see
[Visual Feedback, Heart-Rate Recovery and Swap Policies](#visual-feedback-heart-rate-recovery-and-swap-policies).
The summary reports the classification in `environment` and each answered
suggestion in `suggestions`.

### Replay Integrity

Flags a camera that films a screen playing a workout video:

```dart
await smkit.setConfig(
  config: const SMKitConfig(
    enableReplayIntegrity: true,
    replayIntegrityBlocksCounting: true,    // stop counting while flagged
    replayIntegrityChallengesEnabled: true, // random raise-your-hand prompts
    replayIntegrityChallengeIntervalSeconds: SMKitSecondsRange(45, 90),
  ),
);
```

### Runtime Controls

```dart
await smkit.quitWorkout();
await smkit.pauseSdk();
await smkit.resumeSdk();
await smkit.clearAdaptiveRomCache(); // Android only
```

## Exercise and Workout Options

The Build Workout screen starts empty, loads supported movements on iOS, falls back to the demo catalog on Android, filters out Rowing, and lets you add, remove, reorder, configure, and start exercises.

The builder exposes:
- Duration
- Phone position
- Guidance mode
- Short intro
- Pre-exercise countdown audio
- Rep milestone voice and interval
- Sound on each rep
- Adaptive ROM feedback and warmup reps
- Stretch-set repetitions, seconds, and rest
- Workout continuation

The Android demo intentionally does not show wide-angle camera because that control is iOS-only.

### Adaptive ROM

```dart
SMKitExercise(
  prettyName: 'Squat Regular',
  totalSeconds: 30,
  videoInstruction: 'SquatRegularInstructionVideo',
  detector: 'SquatRegular',
  adaptiveRomFeedbackEnabled: true,
  adaptiveRomWarmupReps: 2,
);
```

### Per-Exercise Audio

```dart
SMKitExercise(
  prettyName: 'High Knees',
  totalSeconds: 30,
  videoInstruction: 'HighKneesInstructionVideo',
  detector: 'HighKnees',
  playPreExerciseCountdown: true,
  playRepMilestoneVoice: true,
  repMilestoneInterval: 5,
  playSoundOnEachRep: true,
);
```

### Stretch Sets

```dart
SMKitExercise(
  prettyName: 'Downward Dog',
  totalSeconds: 40,
  videoInstruction: 'DownwardDogStretchInstructionVideo',
  detector: 'DownwardDogStretch',
  stretchSetConfig: const SMKitStretchSetConfig(
    repetitions: 3,
    secondsPerStretch: 8,
    restSecondsBetweenStretches: 4,
  ),
);
```

### Visual Feedback, Heart-Rate Recovery and Swap Policies

```dart
SMKitExercise(
  detector: 'Crunches',
  totalSeconds: 30,
  enableVisualFeedbacks: true, // this exercise only
  // On an accepted outdoor no-floor suggestion: the SDK's replacement
  // (sdkDefault), no change (keep), or a detector you choose.
  floorSwapPolicy: SMKitExerciseSwapPolicy.replace('StandingObliqueCrunches'),
  chairSwapPolicy: SMKitExerciseSwapPolicy.keep,
  wallSwapPolicy: SMKitExerciseSwapPolicy.sdkDefault,
);

// A rest that measures how far the heart rate drops.
SMKitExercise(
  detector: 'Rest',
  totalSeconds: 60,
  measureHeartRateRecovery: true,
);
```

### Workout Continuation

```dart
final continuation = SMKitWorkoutContinuation(
  introSoundKey: null,
  interactionUnlockSoundKey: '',
  exercises: [
    SMKitExercise(
      prettyName: 'Jumping Jacks',
      totalSeconds: 20,
      videoInstruction: 'JumpingJacksInstructionVideo',
      detector: 'JumpingJacks',
    ),
  ],
);

final workout = SMKitWorkout(
  id: 'built-workout',
  name: 'Built Workout',
  workoutIntro: null,
  exercises: [stretchExercise],
  continuation: continuation,
);
```

The demo Build Workout mode does not attach custom workout sounds.

## Feature Examples

The Feature Examples screen starts one-exercise workouts that show exercise options the builder does not. Each card can also run `prepareWorkout` first to download its assets.

- **Mobility Flow**: a 10-second rhomboid stretch hold, then 3 butterfly reps.

  ```dart
  SMKitExercise.mobilityFlow(const SMKitMobilityFlowConfig([
    SMKitMobilityFlowBlock.hold('RhomboidStretch', repetitions: 1, secondsPerRep: 10),
    SMKitMobilityFlowBlock.reps('ButterflyPose', targetReps: 3),
  ]));
  ```

- **Mobility Flow without the 5-second cue**: two rhomboid stretch holds with `fiveSecondsLeftCueEnabled: false`.
- **Mobility reps**: butterfly pose counted as reps with `mobilityRepConfig: SMKitMobilityRepConfig(targetReps: 6)`.
- **Combination**: `Combo04` with `SMKitCombinationOptions(firstReps: 2, secondReps: 1, fixedSide: SMKitCombinationSide.left)`.
- **Quick motion**: high knees with `SMKitUIElement.quickMotion` and `SMKitQuickMotionParams`.
- **Stretch set with alternating positions**: `LumbarCamelCatSeated` as two sets of 5-second holds. The SDK alternates camel and cat from the detector; `positionDetectors` names both positions in the results.

  ```dart
  stretchSetConfig: const SMKitStretchSetConfig(
    repetitions: 2,
    secondsPerStretch: 5,
    restSecondsBetweenStretches: 3,
    positionDetectors: ['LumbarCamelSeated', 'LumbarCatSeated'],
  ),
  ```

- **Section title with a custom sound**: high knees under a "Cardio" block. `sectionTitleSoundKey` takes an asset key, URL or file path and plays before the exercise intro.

  ```dart
  displayContext: const SMKitExerciseDisplayContext(
    sectionTitle: 'Cardio',
    group: SMKitExerciseDisplayGroup(
      id: 'cardio',
      kind: SMKitExerciseDisplayGroupKind.block,
      number: 1,
    ),
    sectionTitleSoundKey: 'https://example.com/cardio-title.mp3',
  ),
  ```

- **Instruction-rep timing and pace**: squats with `instructionRepTiming`, `paceLimitEnabled: true` and `positionExitVocalsEnabled: false`.
- **Outdoor swap policies**: forces the environment to outdoor and turns on the no-floor suggestion with an example-level `SMKitConfig`. Crunches use `floorSwapPolicy: SMKitExerciseSwapPolicy.replace('StandingObliqueCrunches')` and the Russian twist uses `SMKitExerciseSwapPolicy.keep`.
- **Heart-rate recovery rest**: squats, a 60-second `Rest` with `measureHeartRateRecovery: true`, then squats. Turn on UI Settings › Simulate heart rate first.
- **Visual feedback arrows**: squats with `enableVisualFeedbacks: true`; the summary lists each rep's form in `intervalInsights`.

## Results and Summaries

`exerciseData` events and the `workoutSummaryData` / `assessmentSummaryData`
summary decode into `SMKitExerciseData`, `SMCustomWorkoutData` and
`SMKitAssessmentSummaryData`. The demo's result screen
([lib/WorkoutResultScreen.dart](lib/WorkoutResultScreen.dart)) shows all of
the following.

Per exercise:

| Field | What it holds |
|---|---|
| `summaryBreakdown.performance` | `SMKitRepsPerformance` (reps done and target), `SMKitTimePerformance` (seconds held and target) or `SMKitRomPerformance` (peak ROM and target), with the performance score |
| `summaryBreakdown.technique` | Technique score and how often each feedback occurred |
| `intervalInsights` | One `SMKitFormInterval` per rep (`kind: 'rep'`) or per second of a hold (`kind: 'holdSecond'`): `form` (`clean`, `correction`, `outOfPosition`, `unknown`), `feedbackIds`, and `bpm` when heart rate is available |
| `mobilityFlowBlockIntervalInsights` | The same rows for each Mobility Flow block |
| `peakRangeOfMotion`, `peakRangeOfMotionDegrees` | Peak ROM. iOS reports it from 0 to 100, Android from 0 to 1 |
| `heartRateSummary`, `heartRateAverage`, `heartRatePeak` | Heart rate during the exercise |
| `originalDetector`, `switchedToDetector`, `modificationSource`, `modificationKind` | Set when the exercise was switched |
| `restSuggestionReason`, `restEndReason` | Why an inserted rest started and ended |

Per workout or assessment: `totalScore`, `totalTime`, `heartRateSummary`
(including `recoveryMeasurements` from rests with `measureHeartRateRecovery`),
`suggestions` (each suggestion shown and how it ended) and `environment`.

```dart
onHandle: (status) {
  final data = status.data;
  if (data is SMKitExerciseData) {
    for (final rep in data.intervalInsights ?? const <SMKitFormInterval>[]) {
      debugPrint('${rep.kind} ${rep.index}: ${rep.form} ${rep.feedbackIds}');
    }
    final performance = data.summaryBreakdown?.performance;
    if (performance is SMKitRepsPerformance) {
      debugPrint('${performance.performedReps} of ${performance.targetReps} reps');
    }
  }
},
```

## Body Check

The Body Check screen runs a repeatable 6-move check and scores body areas out
of 100: mobility (side bends, scored on peak ROM), lower body (squats and
lunges, reps against a target) and balance (single-leg stance, seconds held
against a target). It shows a Body score, the area to work on and the
strongest one, a goal for the next check, the change since the last check, and
a history kept on the device.

It uses `SMKitBodyCheck` from the plugin. Scores come from what the user did
against each move's target, not from native exercise scores, so they match on
iOS and Android.

```dart
final check = SMKitBodyCheck(
  id: 'demo-body-check',
  version: 1, // change it when moves or targets change
  moves: [
    SMKitBodyCheckMove(
      category: 'mobility',
      exercise: SMKitExercise(
        detector: 'StandingSideBendLeft',
        totalSeconds: 20,
        // ROM targets differ by platform; Android uses 'SideBendLateralTorsoFlex'.
        scoringParams: ScoringParams.targetRom(targetRom: 'StandingSideBendLateralTorsoFlex'),
      ),
    ),
    SMKitBodyCheckMove(
      category: 'lowerBody',
      exercise: SMKitExercise(
        detector: 'SquatRegular',
        totalSeconds: 30,
        scoringParams: ScoringParams.targetReps(targetReps: 10),
      ),
    ),
    SMKitBodyCheckMove(
      category: 'balance',
      exercise: SMKitExercise(
        detector: 'SingleLegStanceLeft',
        totalSeconds: 20,
        scoringParams: ScoringParams.targetTime(targetTime: 15),
      ),
    ),
  ],
);

await smkit.startCustomizedAssessment(
  assessment: check.toAssessment(),
  onHandle: (status) {
    final data = status.data;
    if (data is SMKitAssessmentSummaryData) {
      final result = check.resultFrom(data);
      debugPrint('Body score ${result.bodyScorePercent}, '
          'mobility ${result.percent('mobility')}%, '
          'work on ${result.focusCategory}');
      // Save result.toJson(); later: newResult.progressSince(savedResult).
    }
  },
);
```

The demo's check is defined in [lib/body_check.dart](lib/body_check.dart),
which also saves results to a local file. A real app would store them in the
user's account.

### Movement Assessment

The Movement Assessment button runs six 20-second functional moves plus high
knees, and shows a ready-to-use card per exercise. The definition
and scoring are in [lib/movement_assessment.dart](lib/movement_assessment.dart);
the screen is [lib/MovementAssessmentScreen.dart](lib/MovementAssessmentScreen.dart).

| Move | Scoring params | Card |
|---|---|---|
| `JeffersonCurl` | ROM `JeffersonCurlHandsReach`, factor 0.5 | Final score = peak ROM × in-position technique |
| `StandingSideBendRight`, `StandingSideBendLeft` | ROM `StandingSideBendLateralTorsoFlex` (Android `SideBendLateralTorsoFlex`), factor 0.5 | Final score = 50 + side-bend score / 2 (0 when there is no score) |
| `SquatRegularOverheadStatic` | ROM `HipCreaseDepth`, factor 0.9 | Final score = peak ROM × in-position technique |
| `StandingKneeRaiseRight`, `StandingKneeRaiseLeft` | Time, 20 s, factor 0.5 | Final score = peak ROM × in-position technique |
| `HighKnees` | Reps (30 s) | Reps done |

Each card shows:

- **Side bends**: Final score, then Flexibility and core activation, Shoulder-elbow
  postural control, Time in position and Max ROM.
- **Holds**: Final score, then Time in position, Max ROM and Average in-position
  technique. Technique is clean time over in-position time from the per-second
  `intervalInsights` rows, or `timeInPositionPerfect / timeInPosition` without
  them.
- **High knees**: reps done, pace per minute, clean reps, average time per rep
  (the first rep is not timed), peak heart rate, and "Even pace until rep N"
  when the pace drops off.
- A colour band per score and per row: low below 33%, moderate below 66%,
  excellent from 66%.
- A per-second hold timeline or per-rep timeline with one bar per row: clean,
  corrected, out of position or no tracking, sized by heart rate when there is
  one. Tap a bar for its cues and timing.

There is no overall score. iOS reports peak ROM from 0 to 100
and Android from 0 to 1; the summary handles both.

## Live Controls and Events

The demo handles every workout event: `exerciseWillStart`, `exerciseData`, `workoutPreparationDidFinish` and `workoutPreparationDidCancel` are recorded in the Event Log screen, along with live-control results. When a summary arrives, the log also lists its `modifications`: swaps, added rests and other changes made during the workout, with `type`, `source`, `sourceDetector`, `appliedDetector`, `pairedDetector`, `restSeconds` and `timestamp`.

On iOS, turn on UI Settings › Emit diagnostics (iOS) to log each native diagnostic with its name, category, severity, message, timestamp, `errorDomain`, `errorCode` and `properties`. Recovered sessions are logged with `sessionResult` and, on iOS, `workoutSummary`.

UI Settings › Heart Rate › Simulate heart rate sends a sample with `updateLiveHeartRate` every 2 seconds while a session runs (95 to 165 bpm and back every 2 minutes), turns on the live heart-rate display, and calls `clearLiveHeartRate` when the session ends.

The SDK screen covers the app during a workout, so UI Settings › Live Controls picks an action that runs a few seconds after each exercise starts:

| Action | API | Platforms |
|--------|-----|-----------|
| Log live progress | `getLiveWorkoutProgress()` | Both |
| Pause, then resume | `pauseSdk()`, `resumeSdk()` | Both |
| Skip / restart exercise | `skipCurrentExercise()`, `restartCurrentExercise()` | Both |
| Add 2 reps to later sets | `updateFutureExerciseTargets(...)` | Android |
| Insert 30 s rest, styled pause | `getWorkoutCommandToken()`, `performWorkoutCommand(...)` | iOS |

```dart
final token = await smkit.getWorkoutCommandToken();
if (token != null) {
  final result = await smkit.performWorkoutCommand(
    SMKitWorkoutCommand.insertRest(30),
    token: token,
  );
  if (!result.accepted) debugPrint(result.reason);
}
```

## SDK Tools

The SDK Tools screen covers calls that do not start a workout:

- `loadInstructionVideo` and `loadInstructionVideoThumbnail` for a detector.
- `predownloadWorkoutAssets` for a list of detectors, optionally with Mobility Flow assets.
- `consumeRecoveredSessionSummaries`: sessions the SDK saved after a fault or after the app was killed mid-workout. The demo also checks right after `configure`; each session is returned only once.
- `mergeAdaptiveRomPilotCache`: the demo saves each exercise's `adaptiveRom` snapshot from workout summaries to a local file and restores them into the SDK on request.
- `getCustomerAssetPath` (local copy only) and `requestCustomerAssetPath`.
- `setVideo` (iOS): run a session on a recorded video instead of the camera.

## Platform Notes

- iOS-only: `setExcludedFeedbacks`, `setVideo`, `getWorkoutCommandToken`, `performWorkoutCommand`, `includesHighlights`, `includesObjectDetectionFeedbacks`, `modelDownloadPolicy`, `enablePerExerciseBodyCalibration`, `showAllSkeletonKeypoints`, body-calibration object detection, object-detection feedbacks, rowing phone calibration, diagnostics, recovered `workoutSummary`, exercise `useWideAngleCamera`, watch companion, and accurate pose estimation controls. `adaptiveRomPercentage` in summaries is iOS only.
- Android-only: `clearAdaptiveRomCache`, `updateFutureExerciseTargets`, `androidConfigString`, `poseModelChoice` during `configure`, and pause buttons `rest` / `switchExercise`.
- iOS-focused: audio mixing and external audio control depend on the native iOS audio session behavior.
- Cross-platform since 1.6.3: heart-rate rest, smart and recovery rest, heart-rate summaries, exercise-switch propagation, correction easing, visual feedbacks, environment classification and outdoor swaps, replay integrity, the Ocean theme, `intervalInsights`, `summaryBreakdown`, suggestions and `SMKitBodyCheck`.
- Cross-platform: `pauseSdk`, `resumeSdk`, live progress, skip and restart, `getSupportedMovements`, `getExerciseType`, Mobility Flow, recovered sessions, phone calibration, session language, core pause buttons, instruction video config, skeleton styling, adaptive ROM, guidance mode, countdown audio, rep audio, stretch sets, phone movement prevention, variation mismatch feedback, button tutorial, and workout continuation.

Having issues? [Contact us](mailto:support@sency.ai) and let us know what the problem is.
