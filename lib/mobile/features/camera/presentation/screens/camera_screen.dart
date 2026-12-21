import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;

import '/mobile/core/service_locator.dart';
import '/mobile/features/camera/presentation/widgets/camera_widget.dart';
import '/mobile/features/camera/presentation/providers/camera_ai_provider.dart';
import '/mobile/features/gallery/data/models/species_model.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/features/camera/presentation/screens/result_screen.dart';

/// Coordina capturas, resultados y persistencia de identificaciones.
///
/// El widget de cámara posee el controlador nativo; Riverpod gestiona la sesión
/// de MegaDetector y SpeciesNet.
class CameraScreen extends ConsumerStatefulWidget {
  final bool isActive;

  const CameraScreen({super.key, required this.isActive});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  final _detectionService = ServiceLocator.detection;
  final _authService = ServiceLocator.auth;
  final _speciesService = ServiceLocator.species;

  bool _isProcessing = false;
  String _processingMessage = 'Detectando animal...';

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      unawaited(ref.read(cameraAiProvider.notifier).activate());
    }
  }

  @override
  void didUpdateWidget(covariant CameraScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      unawaited(ref.read(cameraAiProvider.notifier).deactivate());
    } else if (!oldWidget.isActive && widget.isActive) {
      unawaited(ref.read(cameraAiProvider.notifier).activate());
    }
  }

  void _onCameraReady() {
    if (!mounted || !widget.isActive) return;
    debugPrint('CameraScreen: cámara lista; MegaDetector ya está cargado');
  }

  Future<void> _onImageCaptured(File imageFile) async {
    if (_isProcessing) return;
    final aiState = ref.read(cameraAiProvider);
    if (!aiState.isDetectorReady) {
      _showError(
        aiState.error ??
            (aiState.isInitializing
                ? 'MegaDetector todavía se está cargando.'
                : 'MegaDetector no está disponible.'),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingMessage = 'Detectando animal...';
    });

    final locationFuture = _authService.currentUser == null
        ? Future<Position?>.value(null)
        : _tryGetOptionalLocation();

    try {
      final bytes = await imageFile.readAsBytes();
      debugPrint(
        '[CameraScreen] Archivo recibido para análisis: ${imageFile.path}, '
        '${bytes.length} bytes',
      );
      final decodingStopwatch = Stopwatch()..start();
      final decodedImage = img.decodeImage(bytes);
      if (decodedImage == null) {
        throw Exception('No se pudo decodificar la imagen capturada');
      }
      final image = img.bakeOrientation(decodedImage);
      debugPrint(
        '[CameraScreen] Imagen enviada al flujo IA: '
        '${decodedImage.width}x${decodedImage.height}; '
        'orientada=${image.width}x${image.height}; '
        'decodificacion=${decodingStopwatch.elapsedMilliseconds} ms',
      );
      final result = await ref
          .read(cameraAiProvider.notifier)
          .identifyAnimal(
            image,
            onClassifierStarted: () {
              if (!mounted) return;
              setState(() => _processingMessage = 'Clasificando animal...');
            },
          );
      debugPrint(
        '[CameraScreen] Inferencia completada: '
        'status=${result['status']}, label=${result['label']}, '
        'prediction=${result['prediction']}',
      );

      if (!mounted) return;

      debugPrint('[CameraScreen] Abriendo pantalla de resultado');
      final navigation = Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ResultScreen(result: result, imagePath: imageFile.path),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_saveDetectionAfterResult(result, imageFile, locationFuture));
      });
      await navigation;
    } catch (error) {
      debugPrint('[CameraScreen] Error durante captura/análisis: $error');
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveDetectionAfterResult(
    Map<String, dynamic> result,
    File imageFile,
    Future<Position?> locationFuture,
  ) async {
    debugPrint('[DetectionSave] Resultado visible; iniciando persistencia');
    if (result['status'] != 'ok') {
      debugPrint(
        '[DetectionSave] Omitida: resultado status=${result['status']}',
      );
      return;
    }

    final user = _authService.currentUser;
    if (user == null) {
      debugPrint('[DetectionSave] Omitida: no hay sesión autenticada');
      return;
    }

    final prediction = result['prediction']?.toString() ?? '';
    final predictionSource = result['prediction_source']?.toString() ?? '';
    debugPrint(
      '[DetectionSave] Buscando especie: source=$predictionSource, '
      'prediction=$prediction',
    );

    final SpeciesModel? species;
    try {
      species = await _speciesService.resolveDetectedSpecies(
        prediction: prediction,
        predictionSource: predictionSource,
      );
    } catch (error) {
      debugPrint('[DetectionSave] Error buscando especie: $error');
      return;
    }
    if (species == null) {
      debugPrint(
        '[DetectionSave] Omitida: no se encontró especie compatible '
        'para guardar',
      );
      return;
    }
    debugPrint('[DetectionSave] Especie resuelta: id=${species.id}');

    final position = await locationFuture;
    debugPrint(
      position == null
          ? '[DetectionSave] Ubicación no encontrada; se guardará sin coordenadas'
          : '[DetectionSave] Ubicación encontrada',
    );
    debugPrint('[DetectionSave] Subiendo imagen y guardando detección');

    try {
      await _detectionService.saveDetection(
        imageFile: imageFile,
        speciesId: species.id,
        confidence: (result['confidence'] as num?)?.toDouble(),
        latitude: position?.latitude,
        longitude: position?.longitude,
      );
      debugPrint('[DetectionSave] Detección guardada correctamente');
    } catch (error) {
      debugPrint('[DetectionSave] Error guardando detección: $error');
      if (mounted) {
        _showError('No se pudo guardar el avistamiento. No se asignó XP.');
      }
    }
  }

  bool _locationPermissionAsked = false;

  Future<Position?> _tryGetOptionalLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        debugPrint('[DetectionSave] Ubicación omitida: GPS desactivado');
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          !_locationPermissionAsked) {
        _locationPermissionAsked = true;
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint('[DetectionSave] Ubicación omitida: sin permiso');
        return null;
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null &&
          DateTime.now().difference(lastKnown.timestamp) <
              const Duration(minutes: 2)) {
        return lastKnown;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      ).timeout(const Duration(seconds: 10));
    } on TimeoutException {
      debugPrint('[DetectionSave] Ubicación no encontrada: tiempo agotado');
    } catch (error) {
      debugPrint('[DetectionSave] Ubicación no encontrada: $error');
    }
    return null;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Error: $message')));
  }

  @override
  Widget build(BuildContext context) {
    final aiState = ref.watch(cameraAiProvider);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: CameraWidget(
              isActive: widget.isActive && aiState.isDetectorReady,
              onImageCaptured: _onImageCaptured,
              onCameraReady: _onCameraReady,
            ),
          ),
          if (widget.isActive && !aiState.isDetectorReady && !_isProcessing)
            _buildDetectorStatus(aiState),
          if (_isProcessing) _buildProcessingDialog(),
        ],
      ),
    );
  }

  Widget _buildDetectorStatus(CameraAiState aiState) {
    final error = aiState.error;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: context.palette.cameraSurface,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error == null)
                CircularProgressIndicator(
                  color: context.palette.cameraForeground,
                )
              else
                Icon(
                  Icons.error_outline,
                  color: context.palette.cameraForeground,
                  size: 32,
                ),
              const SizedBox(height: 16),
              Text(
                error == null
                    ? 'Preparando el identificador'
                    : 'No se pudo preparar el identificador.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.cameraForeground,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error == null
                    ? 'La primera carga puede tardar unos segundos. La cámara se activará cuando esté listo.'
                    : 'Puedes volver a intentarlo. Si el problema continúa, reinicia o actualiza la aplicación.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.cameraForeground.withValues(
                    alpha: 0.82,
                  ),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.palette.cameraForeground,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: aiState.isInitializing
                      ? null
                      : () => unawaited(
                          ref.read(cameraAiProvider.notifier).activate(),
                        ),
                  child: const Text('Reintentar'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProcessingDialog() {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: context.palette.cameraSurface,
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: context.palette.cameraForeground,
              ),
              SizedBox(height: 16),
              Text(
                _processingMessage,
                style: TextStyle(
                  color: context.palette.cameraForeground,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
