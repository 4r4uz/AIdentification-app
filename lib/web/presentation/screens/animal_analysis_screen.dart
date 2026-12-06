import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dropzone/flutter_dropzone.dart';
import 'package:image/image.dart' as img;

import '../../core/theme/colors.dart';
import '../../data/services/web_animal_analysis_service.dart';

class AnimalAnalysisScreen extends StatefulWidget {
  const AnimalAnalysisScreen({super.key});

  @override
  State<AnimalAnalysisScreen> createState() => _AnimalAnalysisScreenState();
}

class _AnimalAnalysisScreenState extends State<AnimalAnalysisScreen> {
  static const int _maxFileSizeBytes = 25 * 1024 * 1024;
  static const int _maxDecodedPixels = 8_000_000;
  static const int _maxJpegSourcePixels = 40_000_000;
  static const int _maxPreparedDimension = 1920;

  final _analysisService = WebAnimalAnalysisService();
  DropzoneViewController? _dropzoneController;
  Uint8List? _imageBytes;
  img.Image? _decodedImage;
  WebAnimalAnalysisReport? _report;
  String _fileName = '';
  String? _error;
  String _analysisPhase = '';
  int _fileSizeBytes = 0;
  int _sourceWidth = 0;
  int _sourceHeight = 0;
  int _maxDimension = 1280;
  bool _isDropHovering = false;
  bool _isPreparingImage = false;
  bool _isAnalyzing = false;

  @override
  void dispose() {
    unawaited(
      _analysisService.dispose().catchError((Object error) {
        debugPrint('AnimalAnalysisScreen: error liberando modelos: $error');
      }),
    );
    super.dispose();
  }

  Future<void> _pickImage() async {
    final controller = _dropzoneController;
    if (controller == null) {
      _showError('La zona de carga todavía se está preparando.');
      return;
    }

    try {
      final files = await controller.pickFiles(mime: const ['image/*']);
      if (!mounted) return;
      if (files.isNotEmpty) await _loadImage(files.first);
    } catch (error) {
      if (!mounted) return;
      _showError('No se pudo seleccionar la imagen: $error');
    }
  }

  Future<void> _loadImage(DropzoneFileInterface file) async {
    if (_isPreparingImage || _isAnalyzing) return;
    final controller = _dropzoneController;
    if (controller == null) return;

    setState(() {
      _isPreparingImage = true;
      _error = null;
      _report = null;
      _imageBytes = null;
      _decodedImage = null;
    });

    try {
      final mimeType = await controller.getFileMIME(file);
      if (!mimeType.startsWith('image/')) {
        throw const FormatException('El archivo debe ser una imagen.');
      }

      final fileName = await controller.getFilename(file);
      final fileSize = await controller.getFileSize(file);
      if (fileSize > _maxFileSizeBytes) {
        throw const FormatException(
          'El archivo supera el límite de 25 MB. '
          'Reduce su tamaño antes de cargarlo.',
        );
      }

      final bytes = await controller.getFileData(file);
      if (bytes.length > _maxFileSizeBytes) {
        throw const FormatException(
          'El archivo supera el límite de 25 MB. '
          'Reduce su tamaño antes de cargarlo.',
        );
      }

      final sourceDecoder = img.findDecoderForData(bytes);
      if (sourceDecoder == null) {
        throw const FormatException('El formato de imagen no es compatible.');
      }

      final sourceInfo = sourceDecoder.startDecode(bytes);
      if (sourceInfo == null ||
          sourceInfo.width <= 0 ||
          sourceInfo.height <= 0) {
        throw const FormatException('No se pudieron leer las dimensiones.');
      }

      final sourcePixels = sourceInfo.width * sourceInfo.height;
      img.Decoder decoder = sourceDecoder;
      if (sourceDecoder.format == img.ImageFormat.jpg) {
        if (sourcePixels > _maxJpegSourcePixels) {
          throw const FormatException(
            'La imagen supera el límite de 40 megapíxeles.',
          );
        }

        final scale = _jpegDecodeScale(sourceInfo.width, sourceInfo.height);
        decoder = img.JpegDecoder(maxPixels: _maxJpegSourcePixels, scale: scale)
          ..startDecode(bytes);
      } else if (sourcePixels > _maxDecodedPixels) {
        throw const FormatException(
          'La imagen supera el límite de 8 megapíxeles. '
          'Usa una imagen más pequeña o conviértela a JPEG.',
        );
      }

      final decodedImage = decoder.decodeFrame(0);
      if (decodedImage == null) {
        throw const FormatException('No se pudo leer la imagen.');
      }

      final preparedImage = _resizeForPreview(decodedImage);
      final previewBytes = preparedImage.hasAlpha
          ? img.encodePng(preparedImage)
          : img.encodeJpg(preparedImage, quality: 82);
      final sourceOrientation = decodedImage.exif.imageIfd.orientation;
      final sourceDimensionsSwapped =
          sourceOrientation != null &&
          const [5, 6, 7, 8].contains(sourceOrientation);

      if (!mounted) return;
      setState(() {
        _imageBytes = previewBytes;
        _decodedImage = preparedImage;
        _fileName = fileName;
        _fileSizeBytes = fileSize;
        _sourceWidth = sourceDimensionsSwapped
            ? sourceInfo.height
            : sourceInfo.width;
        _sourceHeight = sourceDimensionsSwapped
            ? sourceInfo.width
            : sourceInfo.height;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isPreparingImage = false);
    }
  }

  Future<void> _analyzeImage() async {
    final image = _decodedImage;
    if (image == null || _isAnalyzing) return;

    setState(() {
      _isAnalyzing = true;
      _analysisPhase = 'Preparando imagen...';
      _error = null;
      _report = null;
    });

    try {
      final report = await _analysisService.analyzeImage(
        image,
        sourceWidth: _sourceWidth,
        sourceHeight: _sourceHeight,
        maxDimension: _maxDimension == 0 ? null : _maxDimension,
        onPhaseChanged: (phase) {
          if (mounted) setState(() => _analysisPhase = phase);
        },
      );
      if (mounted) setState(() => _report = report);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          _analysisPhase = '';
        });
      }
    }
  }

  Future<void> _copyReport() async {
    final report = _report;
    if (report == null) return;

    try {
      final json = const JsonEncoder.withIndent('  ').convert(
        report.toJson(fileName: _fileName, fileSizeBytes: _fileSizeBytes),
      );
      await Clipboard.setData(ClipboardData(text: json));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Informe JSON copiado')));
      }
    } catch (error) {
      _showError('No se pudo copiar el informe: $error');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(right: 10, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          const SizedBox(height: 18),
          _buildDropZone(),
          if (_isPreparingImage) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 8),
            const Text(
              'Leyendo imagen en el navegador…',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _buildError(_error!),
          ],
          if (_decodedImage != null) ...[
            const SizedBox(height: 18),
            _buildImageControls(),
            const SizedBox(height: 16),
            _buildImagePreview(),
          ],
          if (_isAnalyzing) ...[
            const SizedBox(height: 20),
            _buildAnalysisProgress(),
          ],
          if (_report != null) ...[
            const SizedBox(height: 20),
            _buildReport(_report!),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Laboratorio de identificación',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Prueba MegaDetector + SpeciesNet con una imagen local. '
          'No se crea ningún avistamiento ni se sube la imagen. '
          'JPEG de hasta 40 MP se reduce al decodificar; otros formatos admiten '
          'hasta 8 MP y los archivos hasta 25 MB. El laboratorio libera cada '
          'modelo antes de cargar el siguiente.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildDropZone() {
    return Container(
      height: 172,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _isDropHovering
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isDropHovering ? AppColors.primary : AppColors.divider,
          width: _isDropHovering ? 2 : 1,
        ),
      ),
      child: Stack(
        children: [
          DropzoneView(
            operation: DragOperation.copy,
            cursor: CursorType.grab,
            mime: const ['image/*'],
            onCreated: (controller) => _dropzoneController = controller,
            onHover: () => setState(() => _isDropHovering = true),
            onLeave: () => setState(() => _isDropHovering = false),
            onDropFile: (file) {
              setState(() => _isDropHovering = false);
              unawaited(_loadImage(file));
            },
            onError: (message) {
              if (message != null) _showError('Error de carga: $message');
            },
          ),
          IgnorePointer(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isDropHovering
                        ? Icons.file_download_done_rounded
                        : Icons.cloud_upload_outlined,
                    color: AppColors.primary,
                    size: 36,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isDropHovering
                        ? 'Suelta la imagen para cargarla'
                        : 'Arrastra una imagen aquí',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 10,
            child: TextButton.icon(
              onPressed: _isPreparingImage || _isAnalyzing ? null : _pickImage,
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: const Text('Elegir archivo'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageControls() {
    final image = _decodedImage!;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Text(
          '$_fileName · ${_formatBytes(_fileSizeBytes)} · '
          '$_sourceWidth × $_sourceHeight px '
          '(preparada a ${image.width} × ${image.height})',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Máximo lado:',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(width: 10),
            DropdownButton<int>(
              value: _maxDimension,
              dropdownColor: AppColors.surfaceElevated,
              style: const TextStyle(color: AppColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Máxima')),
                DropdownMenuItem(value: 640, child: Text('640 px')),
                DropdownMenuItem(value: 960, child: Text('960 px')),
                DropdownMenuItem(value: 1280, child: Text('1280 px')),
                DropdownMenuItem(value: 1920, child: Text('1920 px')),
              ],
              onChanged: _isAnalyzing
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _maxDimension = value;
                        _report = null;
                      });
                    },
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: _isAnalyzing || _isPreparingImage
                  ? null
                  : _analyzeImage,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Analizar imagen'),
            ),
          ],
        ),
      ],
    );
  }

  int _jpegDecodeScale(int width, int height) {
    for (final scale in const [1, 2, 4, 8]) {
      final scaledWidth = (width + scale - 1) ~/ scale;
      final scaledHeight = (height + scale - 1) ~/ scale;
      if (scaledWidth * scaledHeight <= _maxDecodedPixels &&
          math.max(scaledWidth, scaledHeight) <= _maxPreparedDimension * 2) {
        return scale;
      }
    }
    return 8;
  }

  img.Image _resizeForPreview(img.Image image) {
    final orientation = image.exif.imageIfd.orientation;
    final swapsDimensions =
        orientation != null && const [5, 6, 7, 8].contains(orientation);
    final orientedWidth = swapsDimensions ? image.height : image.width;
    final orientedHeight = swapsDimensions ? image.width : image.height;
    final longestSide = math.max(orientedWidth, orientedHeight);
    if (longestSide <= _maxPreparedDimension) {
      return orientation == null || orientation == 1
          ? image
          : img.bakeOrientation(image);
    }

    final scale = _maxPreparedDimension / longestSide;
    return img.copyResize(
      image,
      width: math.max(1, (orientedWidth * scale).round()),
      height: math.max(1, (orientedHeight * scale).round()),
      interpolation: img.Interpolation.linear,
    );
  }

  Widget _buildImagePreview() {
    final image = _decodedImage!;
    final detection = _detectionFromReport(_report);
    return Container(
      height: 360,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        foregroundPainter: _BoundingBoxPainter(
          imageWidth: image.width,
          imageHeight: image.height,
          detection: detection,
        ),
        child: Image.memory(
          _imageBytes!,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }

  Widget _buildAnalysisProgress() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _analysisPhase,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReport(WebAnimalAnalysisReport report) {
    final result = report.pipelineResult;
    final detected = result['bounding_box'] is Map;
    final prediction = result['prediction']?.toString() ?? '';
    final alternatives = result['alternative_predictions'];
    final detection = _detectionFromReport(report);
    final json = const JsonEncoder.withIndent('  ').convert(
      report.toJson(fileName: _fileName, fileSizeBytes: _fileSizeBytes),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                detected ? 'Resultado del análisis' : 'No se detectó un animal',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _copyReport,
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: const Text('Copiar JSON'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _InfoCard(
              label: 'Identificación',
              value: prediction.isEmpty
                  ? (result['label']?.toString() ?? 'Sin clasificación')
                  : prediction,
            ),
            _InfoCard(
              label: 'Confianza de especie',
              value: _formatConfidence(result['prediction_score']),
            ),
            _InfoCard(
              label: 'Confianza detector',
              value: _formatConfidence(result['detection_confidence']),
            ),
            _InfoCard(
              label: 'Tiempo total',
              value: _formatDuration(report.totalDuration),
            ),
            _InfoCard(
              label: 'Bounding box',
              value: detection == null
                  ? 'No disponible'
                  : '${detection['left']}, ${detection['top']} · '
                        '${detection['width']} × ${detection['height']} px',
            ),
          ],
        ),
        if (alternatives is List && alternatives.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildAlternatives(alternatives),
        ],
        const SizedBox(height: 14),
        _buildTimings(report),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.divider),
          ),
          child: ExpansionTile(
            title: const Text(
              'Información completa del análisis (JSON)',
              style: TextStyle(color: AppColors.textPrimary),
            ),
            iconColor: AppColors.primary,
            collapsedIconColor: AppColors.textSecondary,
            childrenPadding: const EdgeInsets.all(14),
            children: [
              SelectableText(
                json,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAlternatives(List<dynamic> alternatives) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Clasificaciones alternativas',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          for (final item in alternatives.whereType<Map>())
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${item['name'] ?? 'Sin nombre'} · '
                '${item['scientific_name'] ?? ''} · '
                '${_formatConfidence(item['score'])}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimings(WebAnimalAnalysisReport report) {
    final timings = <String, Duration>{
      'Redimensionado': report.resizeDuration,
      'Carga de MegaDetector': report.detectorModelLoadDuration,
      if (report.phaseDurations['detector'] != null)
        'Detección': report.phaseDurations['detector']!,
      if (report.phaseDurations['classifier_model_load'] != null)
        'Carga de SpeciesNet': report.phaseDurations['classifier_model_load']!,
      if (report.phaseDurations['classifier_inference'] != null)
        'Clasificación': report.phaseDurations['classifier_inference']!,
      'Total': report.totalDuration,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tiempos',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          for (final entry in timings.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.key,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  Text(
                    _formatDuration(entry.value),
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildError(String error) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
      ),
      child: SelectableText(
        error,
        style: const TextStyle(color: AppColors.error),
      ),
    );
  }

  Map<String, dynamic>? _detectionFromReport(WebAnimalAnalysisReport? report) {
    final response = report?.pipelineResult['api_response'];
    if (response is! Map) return null;
    final detections = response['detections'];
    if (detections is! List || detections.isEmpty) return null;
    final detection = detections.first;
    if (detection is! Map) return null;
    final box = detection['bbox'];
    if (box is! Map) return null;

    final x = (box['x'] as num?)?.toDouble();
    final y = (box['y'] as num?)?.toDouble();
    final width = (box['width'] as num?)?.toDouble();
    final height = (box['height'] as num?)?.toDouble();
    if (x == null || y == null || width == null || height == null) return null;

    return {
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'left': (x * (report!.analysisWidth)).round(),
      'top': (y * report.analysisHeight).round(),
      'right': ((x + width) * report.analysisWidth).round(),
      'bottom': ((y + height) * report.analysisHeight).round(),
    };
  }

  String _formatConfidence(Object? value) {
    if (value is! num) return '—';
    return '${(value * 100).toStringAsFixed(1)}%';
  }

  String _formatDuration(Duration duration) {
    if (duration.inMilliseconds < 1000) {
      return '${duration.inMilliseconds} ms';
    }
    return '${(duration.inMilliseconds / 1000).toStringAsFixed(2)} s';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _InfoCard extends StatelessWidget {
  final String label;
  final String value;

  const _InfoCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 150, maxWidth: 300),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BoundingBoxPainter extends CustomPainter {
  final int imageWidth;
  final int imageHeight;
  final Map<String, dynamic>? detection;

  const _BoundingBoxPainter({
    required this.imageWidth,
    required this.imageHeight,
    required this.detection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (detection == null) return;

    final scale = math.min(size.width / imageWidth, size.height / imageHeight);
    final offset = Offset(
      (size.width - imageWidth * scale) / 2,
      (size.height - imageHeight * scale) / 2,
    );
    final rect = Rect.fromLTWH(
      offset.dx + (detection!['x'] as double) * imageWidth * scale,
      offset.dy + (detection!['y'] as double) * imageHeight * scale,
      (detection!['width'] as double) * imageWidth * scale,
      (detection!['height'] as double) * imageHeight * scale,
    );
    final paint = Paint()
      ..color = AppColors.success
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _BoundingBoxPainter oldDelegate) =>
      imageWidth != oldDelegate.imageWidth ||
      imageHeight != oldDelegate.imageHeight ||
      detection != oldDelegate.detection;
}
