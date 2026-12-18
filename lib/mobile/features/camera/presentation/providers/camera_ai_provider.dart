import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '/shared/ai/services/animal_identification_service.dart';
import '/shared/ai/services/local_classifier_service.dart';
import '/shared/ai/services/mega_detector_service.dart';

final cameraAiProvider =
    NotifierProvider.autoDispose<CameraAiController, CameraAiState>(
      CameraAiController.new,
    );

class CameraAiState {
  final bool isInitializing;
  final bool isDetectorReady;
  final String? error;

  const CameraAiState({
    this.isInitializing = false,
    this.isDetectorReady = false,
    this.error,
  });
}

class CameraAiController extends Notifier<CameraAiState> {
  final AnimalIdentificationService _identificationService =
      AnimalIdentificationService(
        megaDetectorService: MegaDetectorService(),
        localClassifierService: LocalClassifierService(),
      );

  Future<void>? _initialization;
  Future<void>? _disposal;
  Completer<void>? _inferenceCompletion;
  bool _isActive = false;
  bool _isClosed = false;

  @override
  CameraAiState build() {
    ref.onDispose(_handleProviderDisposed);
    return const CameraAiState();
  }

  Future<void> activate() async {
    if (_isClosed) return;
    _isActive = true;
    
    await Future<void>.microtask(() {});
    if (!_isActive || _isClosed) return;

    final disposal = _disposal;
    if (disposal != null) {
      try {
        await disposal;
      } catch (error) {
        debugPrint(
          'CameraAiController: error cerrando sesión anterior: $error',
        );
        if (!_isClosed) state = CameraAiState(error: error.toString());
        return;
      }
    }
    if (!_isActive || _isClosed) return;

    if (_identificationService.isDetectorLoaded) {
      state = const CameraAiState(isDetectorReady: true);
      return;
    }

    final initialization = _initialization;
    if (initialization != null) {
      await initialization;
      return;
    }

    state = const CameraAiState(isInitializing: true);
    final future = _initializeDetector();
    _initialization = future;
    try {
      await future;
    } finally {
      if (identical(_initialization, future)) _initialization = null;
    }
  }

  Future<void> _initializeDetector() async {
    try {
      debugPrint('CameraAiController: inicializando MegaDetector');
      await _identificationService.initializeDetector();
      if (_isActive && !_isClosed) {
        state = const CameraAiState(isDetectorReady: true);
      }
    } catch (error) {
      debugPrint(
        'CameraAiController: error inicializando MegaDetector: $error',
      );
      if (_isActive && !_isClosed) {
        state = CameraAiState(error: error.toString());
      }
    }
  }

  Future<void> deactivate() async {
    if (_isClosed) return;
    _isActive = false;
    try {
      await _releaseModels();
    } catch (error) {
      debugPrint('CameraAiController: error liberando modelos IA: $error');
      if (!_isClosed) state = CameraAiState(error: error.toString());
    }
  }

  Future<Map<String, dynamic>> identifyAnimal(
    img.Image image, {
    void Function()? onClassifierStarted,
  }) async {
    if (_isClosed || !_isActive || !state.isDetectorReady) {
      throw StateError('El análisis de cámara no está listo');
    }
    if (_inferenceCompletion != null) {
      throw StateError('Ya hay un análisis en curso');
    }

    final completion = Completer<void>();
    _inferenceCompletion = completion;
    try {
      return await _identificationService.identifyAnimal(
        image,
        onClassifierStarted: onClassifierStarted,
      );
    } finally {
      completion.complete();
      if (identical(_inferenceCompletion, completion)) {
        _inferenceCompletion = null;
      }
    }
  }

  Future<void> _releaseModels() async {
    final existingDisposal = _disposal;
    if (existingDisposal != null) {
      await existingDisposal;
      return;
    }

    final disposal = _releaseModelsWhenIdle();
    _disposal = disposal;
    try {
      await disposal;
    } finally {
      if (identical(_disposal, disposal)) _disposal = null;
    }
  }

  Future<void> _releaseModelsWhenIdle() async {
    final inference = _inferenceCompletion;
    if (inference != null) await inference.future;
    await _initialization;

    if (_isActive) return;

    await _identificationService.dispose();
    if (!_isClosed) state = const CameraAiState();
    debugPrint('CameraAiController: modelos IA liberados');
  }

  void _handleProviderDisposed() {
    _isClosed = true;
    _isActive = false;
    unawaited(
      _releaseModels().catchError((Object error, StackTrace stackTrace) {
        debugPrint('CameraAiController: error liberando modelos IA: $error');
      }),
    );
  }
}
