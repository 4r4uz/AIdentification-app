class AchievementModel {
  final int id;
  final String name;
  final String description;
  final String? iconUrl;
  final String requirementType;
  final int requirementValue;
  final int currentValue;
  final DateTime? unlockedAt;

  /// Solo es verdadero en la respuesta que entrega el logro.
  final bool newlyUnlocked;

  const AchievementModel({
    required this.id,
    required this.name,
    required this.description,
    required this.requirementType,
    required this.requirementValue,
    required this.currentValue,
    this.iconUrl,
    this.unlockedAt,
    this.newlyUnlocked = false,
  });

  factory AchievementModel.fromJson(Map<String, dynamic> json) {
    final iconUrl = (json['icon_url'] as String?)?.trim();
    final unlockedAt = json['unlocked_at'] as String?;
    return AchievementModel(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      description: (json['description'] as String?)?.trim() ?? '',
      iconUrl: iconUrl == null || iconUrl.isEmpty ? null : iconUrl,
      requirementType: json['requirement_type'] as String,
      requirementValue: (json['requirement_value'] as num).toInt(),
      currentValue: (json['current_value'] as num).toInt(),
      unlockedAt: unlockedAt == null ? null : DateTime.parse(unlockedAt),
      newlyUnlocked: json['newly_unlocked'] as bool? ?? false,
    );
  }

  bool get isUnlocked => unlockedAt != null;

  /// Un logro obtenido se conserva aunque después baje el conteo.
  double get progress =>
      isUnlocked ? 1 : (currentValue / requirementValue).clamp(0, 1).toDouble();

  String get progressLabel {
    final value = currentValue.clamp(0, requirementValue);
    final unit = switch (requirementType) {
      'detections' => 'avistamientos',
      'species' => 'especies',
      'trivia_correct' => 'aciertos',
      'xp' => 'XP',
      _ => '',
    };
    return '$value de $requirementValue $unit'.trim();
  }
}
