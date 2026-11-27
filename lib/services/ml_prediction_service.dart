import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_litert/flutter_litert.dart';

/// Data class representing normalized inputs for sports event ML prediction.
class SportsPredictionInput {
  final double durationHours; // Typically 0.5 to 4.0 hours
  final double participantRatio; // 0.0 to 1.0 (capacity filled)
  final double playerEnergy; // 0.0 to 1.0 (rest/stamina level)
  final double weatherIndex; // 0.0 to 1.0 (0.0 = comfortable indoor, 1.0 = intense heat/outdoor)

  const SportsPredictionInput({
    this.durationHours = 1.5,
    this.participantRatio = 0.75,
    this.playerEnergy = 0.85,
    this.weatherIndex = 0.35,
  });

  /// Normalize duration to 0.0 - 1.0 range (based on 0 - 4 hours max)
  double get normalizedDuration => (durationHours / 4.0).clamp(0.0, 1.0);

  SportsPredictionInput copyWith({
    double? durationHours,
    double? participantRatio,
    double? playerEnergy,
    double? weatherIndex,
  }) {
    return SportsPredictionInput(
      durationHours: durationHours ?? this.durationHours,
      participantRatio: participantRatio ?? this.participantRatio,
      playerEnergy: playerEnergy ?? this.playerEnergy,
      weatherIndex: weatherIndex ?? this.weatherIndex,
    );
  }
}

/// Data class representing real-time inference results from the on-device LiteRT model.
class SportsPredictionResult {
  final double matchIntensity; // 0.0 to 1.0
  final double readinessScore; // 0.0 to 1.0
  final double winProbability; // 0.0 to 1.0
  final int inferenceLatencyMicros;

  const SportsPredictionResult({
    required this.matchIntensity,
    required this.readinessScore,
    required this.winProbability,
    required this.inferenceLatencyMicros,
  });

  double get latencyMs => inferenceLatencyMicros / 1000.0;

  String get intensityLabel {
    if (matchIntensity >= 0.75) return 'High Intensity';
    if (matchIntensity >= 0.45) return 'Moderate Intensity';
    return 'Low / Casual';
  }

  String get readinessLabel {
    if (readinessScore >= 0.80) return 'Optimal Readiness';
    if (readinessScore >= 0.55) return 'Good Condition';
    return 'Fatigue Alert';
  }

  String get performanceLabel {
    if (winProbability >= 0.75) return 'Prime Form';
    if (winProbability >= 0.50) return 'Competitive';
    return 'Underdog / Sub-optimal';
  }

  String get tacticalRecommendation {
    if (readinessScore < 0.55) {
      return 'Stamina is low: pace your exertion and schedule active hydration timeouts.';
    }
    if (matchIntensity >= 0.75) {
      return 'Peak intensity match ahead: complete dynamic warm-ups and focus on quick recovery intervals.';
    }
    return 'Favorable game conditions: ideal scenario for high tactical engagement and gameplay.';
  }
}

/// Dedicated On-Device Machine Learning Prediction Service powered by LiteRT / TensorFlow Lite.
/// Loads the lightweight sports model once, provides non-blocking real-time inference,
/// and cleanly manages native resources.
class MLPredictionService {
  static final MLPredictionService _instance = MLPredictionService._internal();
  factory MLPredictionService() => _instance;
  MLPredictionService._internal();

  static const String modelAssetPath = 'assets/ml/sports_prediction_model.tflite';

  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  bool _isInitializing = false;
  bool _isDisposed = false;
  Completer<void>? _initCompleter;

  bool get isReady => _interpreter != null && !_isDisposed;

  /// Loads the TFLite model from assets once and initializes background isolate runner.
  Future<void> initialize() async {
    if (_isDisposed) {
      _isDisposed = false;
    }
    if (isReady) return;

    if (_isInitializing && _initCompleter != null) {
      return _initCompleter!.future;
    }

    _isInitializing = true;
    _initCompleter = Completer<void>();

    try {
      debugPrint('[MLPredictionService] Loading LiteRT model from: $modelAssetPath');

      final options = InterpreterOptions()..threads = 2;

      _interpreter = await Interpreter.fromAsset(
        modelAssetPath,
        options: options,
      );
      _interpreter!.allocateTensors();

      // Attempt to spawn non-blocking IsolateInterpreter for zero UI-thread contention
      try {
        _isolateInterpreter = await IsolateInterpreter.create(
          address: _interpreter!.address,
          debugName: 'CampusSportsMLIsolate',
        );
        debugPrint('[MLPredictionService] Background IsolateInterpreter initialized.');
      } catch (isolateError) {
        debugPrint('[MLPredictionService] IsolateInterpreter fallback to standard interpreter: $isolateError');
        _isolateInterpreter = null;
      }

      debugPrint('[MLPredictionService] Model loaded successfully. Input: ${_interpreter?.getInputTensor(0).shape}, Output: ${_interpreter?.getOutputTensor(0).shape}');
      _initCompleter?.complete();
    } catch (e, stack) {
      debugPrint('[MLPredictionService] Initialization failed: $e\n$stack');
      _initCompleter?.completeError(e, stack);
      rethrow;
    } finally {
      _isInitializing = false;
    }
  }

  /// Runs non-blocking on-device inference given the current sports metrics.
  Future<SportsPredictionResult> predict(SportsPredictionInput input) async {
    if (!isReady) {
      await initialize();
    }

    if (_interpreter == null) {
      throw StateError('ML Interpreter is not initialized');
    }

    final inputData = [
      [
        input.normalizedDuration,
        input.participantRatio.clamp(0.0, 1.0),
        input.playerEnergy.clamp(0.0, 1.0),
        input.weatherIndex.clamp(0.0, 1.0),
      ]
    ];

    final outputData = List.filled(1 * 3, 0.0).reshape([1, 3]);

    final stopwatch = Stopwatch()..start();

    if (_isolateInterpreter != null) {
      // Run non-blocking on the background worker isolate
      await _isolateInterpreter!.run(inputData, outputData);
    } else {
      // Fallback synchronous interpreter run
      _interpreter!.run(inputData, outputData);
    }

    stopwatch.stop();

    final predictions = outputData[0] as List<dynamic>;
    final intensity = (predictions[0] as num).toDouble();
    final readiness = (predictions[1] as num).toDouble();
    final performance = (predictions[2] as num).toDouble();

    return SportsPredictionResult(
      matchIntensity: intensity.clamp(0.0, 1.0),
      readinessScore: readiness.clamp(0.0, 1.0),
      winProbability: performance.clamp(0.0, 1.0),
      inferenceLatencyMicros: stopwatch.elapsedMicroseconds,
    );
  }

  /// Safely releases native memory and cancels active isolate runners.
  void dispose() {
    _isDisposed = true;
    try {
      _isolateInterpreter?.close();
    } catch (_) {}
    _isolateInterpreter = null;

    try {
      _interpreter?.close();
    } catch (_) {}
    _interpreter = null;

    debugPrint('[MLPredictionService] Disposed ML resources.');
  }
}
