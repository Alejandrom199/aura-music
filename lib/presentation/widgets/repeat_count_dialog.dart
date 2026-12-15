import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../domain/entities/song.dart';

class RepeatCountBottomSheet extends ConsumerStatefulWidget {
  final Song song;
  final int initialCount;
  final ValueChanged<int> onConfirm;

  const RepeatCountBottomSheet({
    super.key,
    required this.song,
    required this.initialCount,
    required this.onConfirm,
  });

  static Future<void> show({
    required BuildContext context,
    required Song song,
    required int initialCount,
    required ValueChanged<int> onConfirm,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => RepeatCountBottomSheet(
        song: song,
        initialCount: initialCount,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  ConsumerState<RepeatCountBottomSheet> createState() =>
      _RepeatCountBottomSheetState();
}

class _RepeatCountBottomSheetState
    extends ConsumerState<RepeatCountBottomSheet> {
  late int _count;

  @override
  void initState() {
    super.initState();
    // Mínimo profesional de 2 repeticiones y máximo hasta 10 veces
    _count = widget.initialCount >= 2 ? widget.initialCount.clamp(2, 10) : 2;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: tokens.border, width: tokens.borderWidth),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            offset: const Offset(0, -3),
            blurRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: tokens.textSecondary.withAlpha(100),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Icon(
                    Icons.repeat_one_rounded,
                    color: tokens.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Repetir canción N veces',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Selecciona cuántas veces deseas escuchar esta canción consecutivamente antes de continuar con la cola:',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),

              // Chips rápidos de selección Cómic (hasta 10 veces)
              Wrap(
                spacing: 8,
                children: [2, 3, 5, 10].map((number) {
                  final isSelected = _count == number;
                  return ChoiceChip(
                    label: Text('$number veces'),
                    selected: isSelected,
                    selectedColor: tokens.primary,
                    backgroundColor: tokens.surfaceLight,
                    side: BorderSide(
                      color: isSelected ? tokens.primary : tokens.border,
                      width: 1.2,
                    ),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? tokens.primaryButtonForeground
                          : tokens.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _count = number);
                      }
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),

              // Selector numérico Cómic con botones [+] y [-] (mínimo 2, máximo 10)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: tokens.surfaceLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.border, width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cantidad personalizada:',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.remove_circle_outline,
                            color: _count > 2
                                ? tokens.textPrimary
                                : tokens.textSecondary.withAlpha(80),
                          ),
                          onPressed: _count > 2
                              ? () => setState(() => _count--)
                              : null,
                        ),
                        Container(
                          constraints: const BoxConstraints(minWidth: 36),
                          alignment: Alignment.center,
                          child: Text(
                            '$_count',
                            style: TextStyle(
                              color: tokens.primary,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.add_circle_outline,
                            color: _count < 10
                                ? tokens.textPrimary
                                : tokens.textSecondary.withAlpha(80),
                          ),
                          onPressed: _count < 10
                              ? () => setState(() => _count++)
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Botón Confirmar Cómic con sombra dura y alto contraste
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: tokens.comicShadow,
                      offset: const Offset(2.5, 2.5),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  icon: Icon(
                    Icons.repeat_one_rounded,
                    size: 20,
                    color: tokens.primaryButtonForeground,
                  ),
                  label: Text(
                    'Repetir $_count veces',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: tokens.primaryButtonForeground,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: tokens.border, width: 1.8),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () {
                    widget.onConfirm(_count);
                    Navigator.of(context).pop();
                  },
                ),
              ),

              if (widget.initialCount > 0) ...[
                const SizedBox(height: 10),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    widget.onConfirm(0);
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Cancelar repetición personalizada',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
