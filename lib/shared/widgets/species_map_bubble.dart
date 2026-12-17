import 'package:material_ui/material_ui.dart';

class SpeciesMapBubble extends StatelessWidget {
  const SpeciesMapBubble({
    required this.imageUrl,
    required this.speciesName,
    this.size = 48,
    super.key,
  });

  final String? imageUrl;
  final String? speciesName;
  final double size;

  static double sizeForCell(double cellSizeKm) {
    if (cellSizeKm <= 5) return 32;
    if (cellSizeKm <= 10) return 36;
    if (cellSizeKm <= 20) return 40;
    if (cellSizeKm <= 50) return 44;
    return 48;
  }

  @override
  Widget build(BuildContext context) {
    final image = imageUrl?.trim();
    return Semantics(
      label: speciesName?.isNotEmpty == true
          ? speciesName
          : 'Agrupación de avistamientos',
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.onSurface,
            width: 1.5,
          ),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: ClipOval(
          child: image == null || image.isEmpty
              ? _fallback(context)
              : Image.network(
                  image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      _fallback(context),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return _fallback(context);
                  },
                ),
        ),
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.pets,
        color: Theme.of(context).colorScheme.onSurface,
        size: size * 0.52,
      ),
    );
  }
}
