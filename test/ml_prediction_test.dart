import 'package:flutter_test/flutter_test.dart';
import 'package:campus_sports_app/services/ml_prediction_service.dart';

void main() {
  group('SportsPredictionInput & SportsPredictionResult Unit Tests', () {
    test('SportsPredictionInput default values and normalization', () {
      const input = SportsPredictionInput();
      expect(input.durationHours, 1.5);
      expect(input.participantRatio, 0.75);
      expect(input.playerEnergy, 0.85);
      expect(input.weatherIndex, 0.35);
      expect(input.normalizedDuration, 1.5 / 4.0);

      final modified = input.copyWith(durationHours: 3.0, playerEnergy: 0.5);
      expect(modified.durationHours, 3.0);
      expect(modified.normalizedDuration, 0.75);
      expect(modified.playerEnergy, 0.5);
      expect(modified.participantRatio, 0.75);
    });

    test('SportsPredictionResult labels and calculations', () {
      const highIntensityResult = SportsPredictionResult(
        matchIntensity: 0.85,
        readinessScore: 0.90,
        winProbability: 0.80,
        inferenceLatencyMicros: 1500,
      );

      expect(highIntensityResult.latencyMs, 1.5);
      expect(highIntensityResult.intensityLabel, 'High Intensity');
      expect(highIntensityResult.readinessLabel, 'Optimal Readiness');
      expect(highIntensityResult.performanceLabel, 'Prime Form');

      const lowReadinessResult = SportsPredictionResult(
        matchIntensity: 0.30,
        readinessScore: 0.40,
        winProbability: 0.45,
        inferenceLatencyMicros: 2200,
      );

      expect(lowReadinessResult.intensityLabel, 'Low / Casual');
      expect(lowReadinessResult.readinessLabel, 'Fatigue Alert');
      expect(lowReadinessResult.tacticalRecommendation.contains('Stamina is low'), true);
    });
  });
}
