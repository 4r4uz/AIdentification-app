part of '../admin_dashboard_screen.dart';

class _TriviaEditorDialog extends StatefulWidget {
  final Map<String, dynamic>? trivia;

  const _TriviaEditorDialog({this.trivia});

  @override
  State<_TriviaEditorDialog> createState() => _TriviaEditorDialogState();
}

class _TriviaEditorDialogState extends State<_TriviaEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _questionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _pointsController;
  late final TextEditingController _explanationController;
  late final TextEditingController _sourceUrlController;
  late final List<TextEditingController> _optionControllers;
  late String _difficulty;
  late int _correctAnswer;

  @override
  void initState() {
    super.initState();
    final trivia = widget.trivia;
    _questionController = TextEditingController(
      text: trivia?['question']?.toString() ?? '',
    );
    _categoryController = TextEditingController(
      text: trivia?['category']?.toString() ?? '',
    );
    _pointsController = TextEditingController(
      text: (trivia?['points'] as num?)?.toString() ?? '10',
    );
    _explanationController = TextEditingController(
      text: trivia?['explanation']?.toString() ?? '',
    );
    _sourceUrlController = TextEditingController(
      text: trivia?['source_url']?.toString() ?? '',
    );
    final options = trivia?['options'];
    _optionControllers = options is List
        ? options
              .map((option) => TextEditingController(text: option.toString()))
              .toList()
        : <TextEditingController>[];
    while (_optionControllers.length < 4) {
      _optionControllers.add(TextEditingController());
    }
    _difficulty = switch (trivia?['difficulty']?.toString()) {
      'medio' => 'medio',
      'dificil' => 'dificil',
      _ => 'facil',
    };
    _correctAnswer = ((trivia?['correct_answer'] as num?)?.toInt() ?? 0).clamp(
      0,
      _optionControllers.length - 1,
    );
  }

  @override
  void dispose() {
    _questionController.dispose();
    _categoryController.dispose();
    _pointsController.dispose();
    _explanationController.dispose();
    _sourceUrlController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: TextStyle(color: AppColors.textSecondary),
    filled: true,
    fillColor: AppColors.surfaceElevated,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppColors.divider),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppColors.primary),
    ),
  );

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop({
      'question': _questionController.text.trim(),
      'category': _categoryController.text.trim(),
      'difficulty': _difficulty,
      'points': int.parse(_pointsController.text.trim()),
      'options': _optionControllers
          .map((controller) => controller.text.trim())
          .toList(growable: false),
      'correct_answer': _correctAnswer,
      'explanation': _explanationController.text.trim().isEmpty
          ? null
          : _explanationController.text.trim(),
      'source_url': _sourceUrlController.text.trim().isEmpty
          ? null
          : _sourceUrlController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final dialogWidth = (MediaQuery.sizeOf(context).width - 48)
        .clamp(0.0, 640.0)
        .toDouble();
    final categoryWidth = MediaQuery.sizeOf(context).width < 400
        ? 190.0
        : 230.0;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.all(24),
      title: Text(
        widget.trivia == null ? 'Nueva pregunta' : 'Editar pregunta',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 640),
        child: SizedBox(
          width: dialogWidth,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _questionController,
                    maxLines: 2,
                    style: TextStyle(color: AppColors.textPrimary),
                    decoration: _decoration('Pregunta'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Escribe la pregunta.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: categoryWidth,
                        child: TextFormField(
                          controller: _categoryController,
                          style: TextStyle(color: AppColors.textPrimary),
                          decoration: _decoration(
                            'Categoría',
                            hint: 'Ej. aves',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Indica la categoría.'
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: DropdownButtonFormField<String>(
                          initialValue: _difficulty,
                          dropdownColor: AppColors.surfaceElevated,
                          decoration: _decoration('Dificultad'),
                          style: TextStyle(color: AppColors.textPrimary),
                          items: const [
                            DropdownMenuItem(
                              value: 'facil',
                              child: Text('Fácil'),
                            ),
                            DropdownMenuItem(
                              value: 'medio',
                              child: Text('Media'),
                            ),
                            DropdownMenuItem(
                              value: 'dificil',
                              child: Text('Difícil'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _difficulty = value);
                            }
                          },
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: TextFormField(
                          controller: _pointsController,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: AppColors.textPrimary),
                          decoration: _decoration('Puntos'),
                          validator: (value) {
                            final points = int.tryParse(value?.trim() ?? '');
                            return points == null || points <= 0
                                ? 'Usa un valor > 0.'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Respuestas',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(
                          () => _optionControllers.add(TextEditingController()),
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Añadir opción'),
                      ),
                    ],
                  ),
                  Text(
                    'Completa cada opción y selecciona la respuesta correcta.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(_optionControllers.length, (index) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _optionControllers[index],
                              style: TextStyle(color: AppColors.textPrimary),
                              decoration: _decoration('Opción ${index + 1}'),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Completa esta opción.'
                                  : null,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Eliminar opción',
                            onPressed: _optionControllers.length <= 2
                                ? null
                                : () {
                                    setState(() {
                                      _optionControllers
                                          .removeAt(index)
                                          .dispose();
                                      if (_correctAnswer == index) {
                                        _correctAnswer = 0;
                                      } else if (_correctAnswer > index) {
                                        _correctAnswer--;
                                      }
                                    });
                                  },
                            icon: Icon(
                              Icons.remove_circle_outline,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  InputDecorator(
                    decoration: _decoration('Respuesta correcta'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _correctAnswer,
                        isExpanded: true,
                        dropdownColor: AppColors.surfaceElevated,
                        items: List.generate(
                          _optionControllers.length,
                          (index) => DropdownMenuItem(
                            value: index,
                            child: Text('Opción ${index + 1}'),
                          ),
                        ),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _correctAnswer = value);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _explanationController,
                    maxLines: 2,
                    style: TextStyle(color: AppColors.textPrimary),
                    decoration: _decoration(
                      'Explicación (opcional)',
                      hint: 'Se mostrará después de responder.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _sourceUrlController,
                    keyboardType: TextInputType.url,
                    style: TextStyle(color: AppColors.textPrimary),
                    decoration: _decoration('Fuente (opcional)'),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final uri = Uri.tryParse(text);
                      return uri == null ||
                              !uri.hasScheme ||
                              !['http', 'https'].contains(uri.scheme)
                          ? 'Introduce una URL http o https válida.'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Guardar pregunta'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
