import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '/shared/ai/services/animal_identification_service.dart';
import '/shared/ai/services/local_classifier_service.dart';
import '/shared/ai/services/mega_detector_service.dart';

class WebAnimalAnalysisReport {
  final Map<String, dynamic> pipelineResult;
  final int sourceWidth;
  final int sourceHeight;
  final int analysisWidth;
  final int analysisHeight;
  final int? maxDimension;
  final Duration resizeDuration;
  final Duration detectorModelLoadDuration;
  final Map<String, Duration> phaseDurations;
  final Duration totalDuration;

  const WebAnimalAnalysisReport({
    required this.pipelineResult,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.analysisWidth,
    required this.analysisHeight,
    required this.maxDimension,
    required this.resizeDuration,
    required this.detectorModelLoadDuration,
    required this.phaseDurations,
    required this.totalDuration,
  });

  Map<String, dynamic> toJson({
    required String fileName,
    required int fileSizeBytes,
  }) {
    return {
      'image': {
        'file_name': fileName,
        'file_size_bytes': fileSizeBytes,
        'source_width': sourceWidth,
        'source_height': sourceHeight,
        'analysis_width': analysisWidth,
        'analysis_height': analysisHeight,
        'max_dimension': maxDimension,
      },
      'models': {
        'detector': 'MDV6-yolov10-c.onnx',
        'classifier': 'speciesnet_fp32.onnx',
        'runtime': 'ONNX Runtime Web (WASM)',
      },
      'timings_ms': {
        'resize': resizeDuration.inMilliseconds,
        'detector_model_load': detectorModelLoadDuration.inMilliseconds,
        for (final entry in phaseDurations.entries)
          entry.key: entry.value.inMilliseconds,
        'total': totalDuration.inMilliseconds,
      },
      'pipeline_result': pipelineResult,
    };
  }
}

class WebAnimalAnalysisService {
  final AnimalIdentificationService _identificationService =
      AnimalIdentificationService(
        megaDetectorService: MegaDetectorService(),
        localClassifierService: LocalClassifierService(),
      );

  Future<WebAnimalAnalysisReport>? _analysis;
  bool _isDisposed = false;

  Future<WebAnimalAnalysisReport> analyzeImage(
    img.Image sourceImage, {
    required int sourceWidth,
    required int sourceHeight,
    required int? maxDimension,
    void Function(String phase)? onPhaseChanged,
  }) async {
    if (_isDisposed) {
      throw StateError('El servicio de análisis ya fue liberado');
    }
    if (_analysis != null) {
      throw StateError('Ya hay un análisis en curso');
    }

    final analysis = _analyzeImage(
      sourceImage,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      maxDimension: maxDimension,
      onPhaseChanged: onPhaseChanged,
    );
    _analysis = analysis;
    try {
      return await analysis;
    } finally {
      if (identical(_analysis, analysis)) _analysis = null;
    }
  }

  Future<WebAnimalAnalysisReport> _analyzeImage(
    img.Image sourceImage, {
    required int sourceWidth,
    required int sourceHeight,
    required int? maxDimension,
    void Function(String phase)? onPhaseChanged,
  }) async {
    final totalStopwatch = Stopwatch()..start();
    final resizeStopwatch = Stopwatch()..start();
    final image = _resizeImage(sourceImage, maxDimension);
    resizeStopwatch.stop();

    final phaseDurations = <String, Duration>{};
    var detectorModelLoadDuration = Duration.zero;
    late final Map<String, dynamic> pipelineResult;
    try {
      if (!_identificationService.isDetectorLoaded) {
        onPhaseChanged?.call('Cargando MegaDetector...');
        final modelLoadStopwatch = Stopwatch()..start();
        await _identificationService.initializeDetector();
        detectorModelLoadDuration = modelLoadStopwatch.elapsed;
      }

      onPhaseChanged?.call('Detectando animal...');
      pipelineResult = await _identificationService.identifyAnimal(
        image,
        releaseDetectorAfterDetection: true,
        onClassifierStarted: () {
          onPhaseChanged?.call('Cargando y ejecutando SpeciesNet...');
        },
        onPhaseDuration: (phase, duration) {
          phaseDurations[phase] = duration;
        },
      );
    } finally {
      await _identificationService.dispose();
    }

    totalStopwatch.stop();

    return WebAnimalAnalysisReport(
      pipelineResult: pipelineResult,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      analysisWidth: image.width,
      analysisHeight: image.height,
      maxDimension: maxDimension,
      resizeDuration: resizeStopwatch.elapsed,
      detectorModelLoadDuration: detectorModelLoadDuration,
      phaseDurations: phaseDurations,
      totalDuration: totalStopwatch.elapsed,
    );
  }

  img.Image _resizeImage(img.Image image, int? maxDimension) {
    if (maxDimension == null) return image;

    final scale = math.min(
      1.0,
      maxDimension / math.max(image.width, image.height),
    );
    if (scale == 1) return image;

    return img.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.linear,
    );
  }

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;

    final analysis = _analysis;
    try {
      if (analysis != null) await analysis;
    } finally {
      await _identificationService.dispose();
    }
  }
}
