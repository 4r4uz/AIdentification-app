import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/colors.dart';

typedef SignedImageUrlLoader = Future<String> Function(
  String bucketName,
  String path,
  int expiresInSeconds,
);

/// Miniatura de imagen con resolución de URL desde Supabase Storage.
///
/// Por defecto usa el bucket privado `detection-images`, que requiere enlaces
/// firmados. Los demás buckets se tratan como públicos. Una URL completa se usa
/// sin cambios. Si la imagen no se puede obtener, se muestra un ícono.
class DetectionThumbnail extends StatefulWidget {
  static const String detectionImagesBucket = 'detection-images';

  final String? imagePath;
  final double size;
  final bool fullWidth;
  final String bucketName;

  const DetectionThumbnail({
    super.key,
    required this.imagePath,
    required this.size,
    this.fullWidth = false,
    this.bucketName = detectionImagesBucket,
  });

  /// Reemplazable en pruebas para no depender de Supabase.
  @visibleForTesting
  static SignedImageUrlLoader signedUrlLoader = _createSignedUrl;

  @visibleForTesting
  static void clearSignedUrlCache() => _signedUrls.clear();

  static const int _signedUrlSeconds = 3600;

  /// Los enlaces se renuevan antes de que venzan.
  static const Duration _signedUrlReuse = Duration(minutes: 50);

  static final Map<String, ({Future<String?> url, DateTime renewAt})>
  _signedUrls = {};

  static Future<String> _createSignedUrl(
    String bucketName,
    String path,
    int expiresInSeconds,
  ) => Supabase.instance.client.storage
      .from(bucketName)
      .createSignedUrl(path, expiresInSeconds);

  static Future<String?> _signedUrl(String bucketName, String path) {
    final key = '$bucketName/$path';
    final now = DateTime.now();
    final cached = _signedUrls[key];
    if (cached != null && now.isBefore(cached.renewAt)) return cached.url;

    final url = _requestSignedUrl(key, bucketName, path);
    _signedUrls[key] = (url: url, renewAt: now.add(_signedUrlReuse));
    return url;
  }

  static Future<String?> _requestSignedUrl(
    String key,
    String bucketName,
    String path,
  ) async {
    try {
      return await signedUrlLoader(bucketName, path, _signedUrlSeconds);
    } catch (error) {
      // No se conserva el fallo, para reintentar en la próxima carga.
      _signedUrls.remove(key);
      debugPrint('[DetectionThumbnail] No se pudo firmar $key: $error');
      return null;
    }
  }

  @override
  State<DetectionThumbnail> createState() => _DetectionThumbnailState();
}

class _DetectionThumbnailState extends State<DetectionThumbnail> {
  late Future<String?> _urlFuture;

  @override
  void initState() {
    super.initState();
    _urlFuture = _resolveImageUrl();
  }

  @override
  void didUpdateWidget(DetectionThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.bucketName != widget.bucketName) {
      _urlFuture = _resolveImageUrl();
    }
  }

  Future<String?> _resolveImageUrl() async {
    final path = widget.imagePath?.trim() ?? '';
    if (path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    if (widget.bucketName == DetectionThumbnail.detectionImagesBucket) {
      return DetectionThumbnail._signedUrl(widget.bucketName, path);
    }
    try {
      return Supabase.instance.client.storage
          .from(widget.bucketName)
          .getPublicUrl(path);
    } catch (_) {
      return null;
    }
  }

  Widget _buildPlaceholder() =>
      Icon(Icons.pets_outlined, color: AppColors.textSecondary, size: 20);

  Widget _buildLoading() => Center(
    child: SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: AppColors.primary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: widget.fullWidth ? double.infinity : widget.size,
        height: widget.size,
        color: AppColors.surfaceElevated,
        child: FutureBuilder<String?>(
          future: _urlFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return _buildLoading();
            }
            final url = snapshot.data;
            if (url == null) return _buildPlaceholder();
            return Image.network(
              url,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : _buildLoading(),
              errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
            );
          },
        ),
      ),
    );
  }
}
