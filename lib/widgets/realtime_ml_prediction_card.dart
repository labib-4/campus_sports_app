import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/ml_prediction_service.dart';
import '../theme/app_theme.dart';

/// Real-time interactive On-Device ML Prediction Card using LiteRT / TFLite.
/// Runs continuous, zero-latency inference on device without network calls.
class RealtimeMLPredictionCard extends StatefulWidget {
  const RealtimeMLPredictionCard({super.key});

  @override
  State<RealtimeMLPredictionCard> createState() =>
      _RealtimeMLPredictionCardState();
}

class _RealtimeMLPredictionCardState extends State<RealtimeMLPredictionCard> {
  final MLPredictionService _mlService = MLPredictionService();

  SportsPredictionInput _input = const SportsPredictionInput();
  SportsPredictionResult? _result;
  bool _isLoading = true;
  String? _errorMessage;
  bool _isExpanded = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _initAndPredict();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _initAndPredict() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _mlService.initialize();
      final res = await _mlService.predict(_input);
      if (mounted) {
        setState(() {
          _result = res;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _onInputChanged(SportsPredictionInput newInput) {
    setState(() {
      _input = newInput;
    });

    // Debounce inference slightly for silky-smooth 60fps slider dragging
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 30), () async {
      if (!mounted) return;
      try {
        final res = await _mlService.predict(_input);
        if (mounted) {
          setState(() {
            _result = res;
          });
        }
      } catch (e) {
        debugPrint('[RealtimeMLPredictionCard] Prediction error: $e');
      }
    });
  }

  void _applyPreset(String name) {
    SportsPredictionInput preset;
    switch (name) {
      case 'Casual Match':
        preset = const SportsPredictionInput(
          durationHours: 1.0,
          participantRatio: 0.50,
          playerEnergy: 0.90,
          weatherIndex: 0.20,
        );
        break;
      case 'League Derby':
        preset = const SportsPredictionInput(
          durationHours: 2.0,
          participantRatio: 0.85,
          playerEnergy: 0.70,
          weatherIndex: 0.55,
        );
        break;
      case 'Finals / High Heat':
        preset = const SportsPredictionInput(
          durationHours: 3.5,
          participantRatio: 1.0,
          playerEnergy: 0.55,
          weatherIndex: 0.85,
        );
        break;
      default:
        preset = const SportsPredictionInput();
    }
    _onInputChanged(preset);
  }

  Color _getIntensityColor(double intensity) {
    if (intensity >= 0.75) return AppColors.error;
    if (intensity >= 0.45) return AppColors.warning;
    return AppColors.success;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final intensityColor = _result != null
        ? _getIntensityColor(_result!.matchIntensity)
        : AppColors.primary;

    return Card(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        0,
        AppSpacing.base,
        AppSpacing.md,
      ),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.roundedLg,
        side: const BorderSide(color: AppColors.border, width: 1.2),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.roundedLg,
          gradient: LinearGradient(
            colors: [
              AppColors.surface,
              AppColors.primaryContainer.withValues(alpha: 0.25),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: AppRadius.roundedMd,
                    ),
                    child: const Icon(
                      Icons.bolt,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'LiteRT Predictor',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.15),
                                borderRadius: AppRadius.roundedFull,
                                border: Border.all(
                                  color: AppColors.success.withValues(alpha: 0.3),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AppColors.success,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'On-Device',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _result != null
                              ? 'Edge inference • ${_result!.latencyMs.toStringAsFixed(1)} ms latency'
                              : 'Real-time TensorFlow Lite inference',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh / Run Inference',
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _isLoading ? null : _initAndPredict,
                  ),
                  IconButton(
                    tooltip: _isExpanded ? 'Show less' : 'Adjust inputs',
                    icon: Icon(
                      _isExpanded ? Icons.tune : Icons.tune_outlined,
                      color: _isExpanded ? AppColors.primary : AppColors.textSecondary,
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() {
                        _isExpanded = !_isExpanded;
                      });
                    },
                  ),
                ],
              ),

              if (_isLoading) ...[
                const SizedBox(height: AppSpacing.md),
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ] else if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Inference error: $_errorMessage',
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ] else if (_result != null) ...[
                const SizedBox(height: AppSpacing.md),

                // Main Metric Row
                Row(
                  children: [
                    // Intensity Gauge Card
                    Expanded(
                      flex: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppRadius.roundedMd,
                          border: Border.all(
                            color: intensityColor.withValues(alpha: 0.3),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'INTENSITY',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: intensityColor,
                                  ),
                                ),
                                Text(
                                  '${(_result!.matchIntensity * 100).toInt()}%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: intensityColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: AppRadius.roundedFull,
                              child: LinearProgressIndicator(
                                value: _result!.matchIntensity,
                                minHeight: 5,
                                backgroundColor:
                                    intensityColor.withValues(alpha: 0.15),
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(intensityColor),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _result!.intensityLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),

                    // Readiness Score Card
                    Expanded(
                      flex: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppRadius.roundedMd,
                          border: Border.all(
                            color: AppColors.secondary.withValues(alpha: 0.25),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'READINESS',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: AppColors.secondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${(_result!.readinessScore * 100).toInt()}%',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              _result!.readinessLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),

                    // Performance Win Index Card
                    Expanded(
                      flex: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppRadius.roundedMd,
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'FORM INDEX',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${(_result!.winProbability * 100).toInt()}%',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              _result!.performanceLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.sm),

                // Tactical Recommendation
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm + 2,
                    vertical: AppSpacing.xs + 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer.withValues(alpha: 0.4),
                    borderRadius: AppRadius.roundedSm,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.insights,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _result!.tacticalRecommendation,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Expanded Interactive Inputs Section
              if (_isExpanded) ...[
                const SizedBox(height: AppSpacing.sm),
                const Divider(),
                const SizedBox(height: AppSpacing.xs),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Live Parameter Adjustment',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Instant On-Device Run',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),

                // Preset Chips
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ActionChip(
                      label: const Text('Casual Match', style: TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyPreset('Casual Match'),
                    ),
                    ActionChip(
                      label: const Text('League Derby', style: TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyPreset('League Derby'),
                    ),
                    ActionChip(
                      label: const Text('Finals / High Heat', style: TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyPreset('Finals / High Heat'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),

                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 210),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Slider 1: Match Duration
                        _buildSliderRow(
                          label: 'Match Duration',
                          valueDisplay: '${_input.durationHours.toStringAsFixed(1)} hrs',
                          value: _input.durationHours,
                          min: 0.5,
                          max: 4.0,
                          onChanged: (val) => _onInputChanged(
                            _input.copyWith(durationHours: val),
                          ),
                        ),

                        // Slider 2: Player Energy / Rest
                        _buildSliderRow(
                          label: 'Player Stamina / Energy',
                          valueDisplay: '${(_input.playerEnergy * 100).toInt()}%',
                          value: _input.playerEnergy,
                          min: 0.1,
                          max: 1.0,
                          onChanged: (val) => _onInputChanged(
                            _input.copyWith(playerEnergy: val),
                          ),
                        ),

                        // Slider 3: Attendance / Roster Load
                        _buildSliderRow(
                          label: 'Roster / Attendance Load',
                          valueDisplay: '${(_input.participantRatio * 100).toInt()}%',
                          value: _input.participantRatio,
                          min: 0.1,
                          max: 1.0,
                          onChanged: (val) => _onInputChanged(
                            _input.copyWith(participantRatio: val),
                          ),
                        ),

                        // Slider 4: Weather / Thermal Factor
                        _buildSliderRow(
                          label: 'Weather & Heat Strain',
                          valueDisplay: '${(_input.weatherIndex * 100).toInt()}%',
                          value: _input.weatherIndex,
                          min: 0.0,
                          max: 1.0,
                          onChanged: (val) => _onInputChanged(
                            _input.copyWith(weatherIndex: val),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 400.ms, curve: Curves.easeOutCubic)
        .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic);
  }

  Widget _buildSliderRow({
    required String label,
    required String valueDisplay,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                valueDisplay,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: AppColors.primary,
              inactiveTrackColor: AppColors.border,
              thumbColor: AppColors.primary,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
