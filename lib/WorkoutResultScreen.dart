import 'package:flutter/material.dart';
import 'package:flutter_smkit_ui/flutter_smkit_ui.dart';

/// Shows every field of an assessment or workout summary that the demo knows,
/// including the 1.6.3 score breakdown, per-rep / per-second records,
/// heart rate, suggestions and environment.
class WorkoutResultScreen extends StatelessWidget {
  final Object workoutResult;

  const WorkoutResultScreen({super.key, required this.workoutResult});

  @override
  Widget build(BuildContext context) {
    final data = workoutResult;
    final assessment = data is SMKitAssessmentSummaryData ? data : null;
    final workout = data is SMCustomWorkoutData ? data : null;
    final exercises =
        assessment?.exercises ?? workout?.exercises ?? <SMKitExerciseData>[];
    final sessionId = assessment?.sessionId ?? workout?.sessionId;
    final totalScore = assessment?.totalScore ?? workout?.totalScore;
    final totalTime = assessment?.totalTime ?? workout?.totalTime;
    final heartRate =
        assessment?.heartRateSummary ?? workout?.heartRateSummary;
    final suggestions = assessment?.suggestions ?? workout?.suggestions;
    final environment = assessment?.environment ?? workout?.environment;

    return Scaffold(
      appBar: AppBar(title: const Text('Workout Result')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (sessionId != null) Text('Session: $sessionId'),
          if (totalScore != null) Text('Session score: $totalScore'),
          if (totalTime != null) Text('Total time: ${_seconds(totalTime)}'),
          if (environment != null) _environment(environment),
          if (heartRate != null) _heartRateCard('Session heart rate', heartRate),
          if (suggestions != null && suggestions.isNotEmpty)
            _suggestions(suggestions),
          if (exercises.isEmpty) Text(data.toString()),
          for (var index = 0; index < exercises.length; index++)
            _exerciseCard(index + 1, exercises[index]),
        ],
      ),
    );
  }

  static String _seconds(num value) => '${value.toStringAsFixed(1)}s';

  static Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 2),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  Widget _environment(SMKitWorkoutEnvironmentSummary environment) {
    final confidence = environment.confidence;
    return Text(
      'Environment: ${environment.environment}'
      '${confidence == null ? '' : ' (${(confidence * 100).round()}% confident)'}'
      '${environment.isForcedForTesting ? ', forced for testing' : ''}'
      '${environment.changes.length > 1 ? ', changed ${environment.changes.length - 1}×' : ''}',
    );
  }

  Widget _heartRateCard(String title, SMKitHeartRateSummary summary) {
    final zones = summary.zoneMs;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(title),
            Text(
              'Min / avg / max: ${summary.minBpm ?? '—'} / '
              '${summary.averageBpm?.round() ?? '—'} / ${summary.maxBpm ?? '—'} bpm',
            ),
            Text(
              'Covered ${_seconds(summary.coveredMs / 1000)}, '
              'no data ${_seconds(summary.unknownMs / 1000)}',
            ),
            if (zones != null)
              Text(
                'Time in zones 1–5: '
                '${zones.map((ms) => '${(ms / 1000).round()}s').join(' · ')}',
              ),
            for (final recovery in summary.recoveryMeasurements ?? const [])
              Text(
                'Recovery after ${recovery.detector}: '
                '${recovery.startBpm ?? '—'} → ${recovery.endBpm ?? '—'} bpm '
                '(${recovery.dropBpm == null ? recovery.status : '−${recovery.dropBpm}'})',
              ),
          ],
        ),
      ),
    );
  }

  Widget _suggestions(List<SMKitWorkoutSuggestionEvent> suggestions) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title('Suggestions'),
            for (final suggestion in suggestions)
              Text(
                '${suggestion.type}: ${suggestion.outcome}'
                '${suggestion.selectedOption == null ? '' : ' (${suggestion.selectedOption})'}'
                '${suggestion.suggestedDetector == null ? '' : ' → ${suggestion.suggestedDetector}'}'
                '${suggestion.answeredBy == null ? '' : ' via ${suggestion.answeredBy}'}',
              ),
          ],
        ),
      ),
    );
  }

  static String _breakdownLine(SMKitPerformanceBreakdown performance) {
    final score = performance.performanceScore?.round();
    final detail = switch (performance) {
      SMKitRepsPerformance p =>
        'reps ${p.performedReps ?? '—'} of ${p.targetReps ?? '—'}',
      SMKitTimePerformance p =>
        'held ${p.timeInPosition?.toStringAsFixed(1) ?? '—'}s of ${p.targetTime?.toStringAsFixed(0) ?? '—'}s',
      SMKitRomPerformance p =>
        'peak ROM ${p.peakRangeOfMotion ?? '—'} (${p.targetRomCriteria ?? 'no target'})',
      _ => performance.type ?? 'unknown',
    };
    return 'Performance${score == null ? '' : ' $score'}: $detail';
  }

  static String _intervalLine(SMKitFormInterval row) {
    final label = row.kind == 'rep' ? 'Rep ${row.index}' : 'Second ${row.index}';
    final extra = [
      if (row.repetition != null) 'set ${row.repetition}',
      if (row.bpm != null) '${row.bpm} bpm',
      if (row.feedbackIds.isNotEmpty) row.feedbackIds.join(', '),
    ];
    return '$label: ${row.form}${extra.isEmpty ? '' : ' · ${extra.join(' · ')}'}';
  }

  Widget _intervals(String title, List<SMKitFormInterval> rows) {
    final clean = rows.where((row) => row.form == 'clean').length;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('$title: ${rows.length} rows, $clean clean'),
      children: [
        for (final row in rows)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(_intervalLine(row)),
          ),
      ],
    );
  }

  Widget _exerciseCard(int number, SMKitExerciseData exercise) {
    final insights = exercise.internalInsights?['entries'];
    final breakdown = exercise.summaryBreakdown;
    final intervals = exercise.intervalInsights;
    final flowBlocks = exercise.mobilityFlowBlockIntervalInsights;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exercise $number: ${exercise.exerciseInfo?.prettyName ?? exercise.summaryTitle ?? 'Unknown'}',
            ),
            Text(
              'Duration: ${exercise.startTime ?? '—'} → ${exercise.endTime ?? '—'}',
            ),
            if (exercise.originalDetector != null ||
                exercise.switchedToDetector != null)
              Text(
                'Switched: ${exercise.originalDetector ?? '—'} → '
                '${exercise.switchedToDetector ?? '—'}'
                ' (${exercise.modificationKind ?? 'switched'}'
                '${exercise.modificationSource == null ? '' : ', ${exercise.modificationSource}'})',
              ),
            if (exercise.repsPerformed != null)
              Text(
                'Reps: ${exercise.repsPerformed} (${exercise.repsPerformedPerfect ?? 0} perfect)',
              ),
            if (exercise.timeInPosition != null)
              Text('Time in position: ${exercise.timeInPosition}s'),
            if (exercise.peakRangeOfMotion != null)
              Text(
                'Peak ROM: ${exercise.peakRangeOfMotion}'
                '${exercise.peakRangeOfMotionDegrees == null ? '' : ' (${exercise.peakRangeOfMotionDegrees}°)'}',
              ),
            if (exercise.adaptiveRomPercentage != null)
              Text('Of adaptive ROM target: ${exercise.adaptiveRomPercentage}'),
            if (breakdown?.performance != null)
              Text(_breakdownLine(breakdown!.performance!)),
            if (breakdown?.technique != null) ...[
              Text(
                'Technique: ${breakdown!.technique!.techniqueScore?.round() ?? '—'}',
              ),
              for (final feedback in breakdown.technique!.feedbacks)
                Text(
                  '  ${feedback.type ?? '—'}: '
                  '${((feedback.occurrenceRate ?? 0) * 100).round()}% of the time',
                ),
            ],
            if (exercise.heartRateAverage != null ||
                exercise.heartRatePeak != null)
              Text(
                'Heart rate: avg ${exercise.heartRateAverage ?? '—'}, '
                'peak ${exercise.heartRatePeak ?? '—'} bpm',
              ),
            if (exercise.restSuggestionReason != null)
              Text('Rest suggested for: ${exercise.restSuggestionReason}'),
            if (exercise.restEndReason != null)
              Text('Rest ended by: ${exercise.restEndReason}'),
            if (exercise.adaptiveRom != null)
              Text('Adaptive ROM: ${exercise.adaptiveRom}'),
            if (exercise.positionRepConfig != null)
              Text('Position reps: ${exercise.positionRepConfig}'),
            if (exercise.avgRepTimeSeconds != null)
              Text('Average rep time: ${exercise.avgRepTimeSeconds}s'),
            if (exercise.maxConsecutiveHoldSeconds != null)
              Text('Longest hold: ${exercise.maxConsecutiveHoldSeconds}s'),
            if (exercise.maxConsecutivePerfectHoldSeconds != null)
              Text(
                'Longest perfect hold: ${exercise.maxConsecutivePerfectHoldSeconds}s',
              ),
            if (intervals != null && intervals.isNotEmpty)
              _intervals(
                intervals.first.kind == 'rep' ? 'Per rep' : 'Per second',
                intervals,
              ),
            if (flowBlocks != null)
              for (var block = 0; block < flowBlocks.length; block++)
                if (flowBlocks[block]?.isNotEmpty ?? false)
                  _intervals(
                    'Mobility Flow block ${block + 1}',
                    flowBlocks[block]!,
                  ),
            if (insights is List && insights.isNotEmpty) ...[
              _title('Assessment insights'),
              for (final entry in insights)
                if (entry is Map)
                  Text(
                    '${entry['insight'] ?? ''}${entry['impact'] == null ? '' : ' (${entry['impact']})'}',
                  ),
            ],
          ],
        ),
      ),
    );
  }
}
