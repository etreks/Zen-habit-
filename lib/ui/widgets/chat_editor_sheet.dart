import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';

class ChatEditorResult {
  final bool saved;
  final bool deleted;
  final String? habitId;

  const ChatEditorResult({
    this.saved = false,
    this.deleted = false,
    this.habitId,
  });
}

/// Minimalist bottom sheet to create, customize, or delete any focus chat.
Future<ChatEditorResult?> showChatEditorSheet({
  required BuildContext context,
  required AppDatabase db,
  Habit? existingHabit,
}) {
  return showModalBottomSheet<ChatEditorResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ChatEditorSheetBody(
      db: db,
      existingHabit: existingHabit,
    ),
  );
}

class _ChatEditorSheetBody extends StatefulWidget {
  final AppDatabase db;
  final Habit? existingHabit;

  const _ChatEditorSheetBody({
    required this.db,
    this.existingHabit,
  });

  @override
  State<_ChatEditorSheetBody> createState() => _ChatEditorSheetBodyState();
}

class _ChatEditorSheetBodyState extends State<_ChatEditorSheetBody> {
  static const List<int> _goalOptions = [15, 30, 45, 60, 90, 120];

  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TextEditingController _customGoalController;
  late String _selectedColorId;
  late int _selectedGoal;
  late ChatTimerStyle _selectedStyle;
  Set<String> _occupiedColorIds = {};
  bool _usingCustomGoal = false;
  bool _isObsession = false;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existingHabit != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingHabit;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _bioController = TextEditingController(text: existing?.purpose ?? '');
    _selectedColorId = existing?.calendarColorId ?? '9';
    _selectedGoal = existing?.goal ?? 45;
    _usingCustomGoal = !_goalOptions.contains(_selectedGoal);
    _customGoalController =
        TextEditingController(text: _selectedGoal.toString());
    final detected = existing != null
        ? DefaultHabits.detectTimerStyle(
            DefaultHabits.decodePresets(existing.presetsJson),
          )
        : ChatTimerStyle.flexible;
    _selectedStyle = detected == ChatTimerStyle.deep
        ? ChatTimerStyle.deep
        : ChatTimerStyle.flexible;

    widget.db.getTopLevelHabits().then((habits) {
      if (!mounted) return;
      final occupied = <String>{
        for (final h in habits)
          if (h.id != existing?.id) h.calendarColorId,
      };
      String nextColor = _selectedColorId;
      if (!_isEditing && occupied.contains(nextColor)) {
        for (final opt in GoogleCalendarColors.presets) {
          if (!occupied.contains(opt.id)) {
            nextColor = opt.id;
            break;
          }
        }
      }
      setState(() {
        _occupiedColorIds = occupied;
        _selectedColorId = nextColor;
      });
    });

    if (existing != null) {
      widget.db.getObsessionHabitId().then((id) {
        if (mounted && id == existing.id) {
          setState(() => _isObsession = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _customGoalController.dispose();
    super.dispose();
  }

  String _formatGoalLabel(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give this chat a name.');
      return;
    }

    if (_usingCustomGoal) {
      final customMins = int.tryParse(_customGoalController.text.trim());
      if (customMins == null || customMins < 5 || customMins > 480) {
        setState(
          () => _error = 'Enter a daily goal between 5 and 480 minutes.',
        );
        return;
      }
      _selectedGoal = customMins;
    }

    final bio = _bioController.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final presets = DefaultHabits.presetsForStyle(
        _selectedStyle,
        goal: _selectedGoal,
      );

      if (_isEditing) {
        final habit = widget.existingHabit!;
        await widget.db.updateHabitDetails(
          id: habit.id,
          name: name,
          purpose: bio,
          goal: _selectedGoal,
          defaultSessionTitle: name,
          calendarColorId: _selectedColorId,
          presets: presets,
        );
        final currentObs = await widget.db.getObsessionHabitId();
        if (_isObsession) {
          await widget.db.setObsessionHabitId(habit.id);
        } else if (currentObs == habit.id) {
          await widget.db.setObsessionHabitId(null);
        }
        if (mounted) {
          Navigator.of(context).pop(
            ChatEditorResult(saved: true, habitId: habit.id),
          );
        }
      } else {
        final created = await widget.db.createCustomHabit(
          name: name,
          purpose: bio,
          calendarColorId: _selectedColorId,
          goal: _selectedGoal,
          presets: presets,
        );
        if (_isObsession) {
          await widget.db.setObsessionHabitId(created.id);
        }
        if (mounted) {
          Navigator.of(context).pop(
            ChatEditorResult(saved: true, habitId: created.id),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save chat.';
        });
      }
    }
  }

  Future<void> _confirmDelete() async {
    final habit = widget.existingHabit;
    if (habit == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.secondarySystemBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text('Delete "${habit.name}"?', style: AppTheme.title3),
        content: Text(
          'This removes the chat along with its local sessions and bottlenecks.',
          style: AppTheme.footnote.copyWith(height: 1.45),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: AppTheme.footnote.copyWith(color: AppTheme.labelSecondary),
            ),
          ),
          FilledButton(
            key: const Key('confirm_delete_chat_button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.systemRed,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: AppTheme.headline.copyWith(
                fontSize: 14,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _saving = true);
      await widget.db.deleteCustomHabit(habit.id);
      await ZenAccountService(db: widget.db).recordDeletedChatId(habit.id);
      if (mounted) {
        Navigator.of(context).pop(
          ChatEditorResult(deleted: true, habitId: habit.id),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final selectedColor = GoogleCalendarColors.byId(_selectedColorId).color;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.systemBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(22, 12, 22, 22 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subtle drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.separator,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Secondary eyebrow row + Save/Create pill
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'EDIT CHAT' : 'NEW CHAT',
                      key: const Key('chat_editor_eyebrow'),
                      style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
                    ),
                  ),
                  FilledButton(
                    key: const Key('chat_editor_save_button'),
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.labelPrimary,
                      foregroundColor: AppTheme.systemBackground,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                    ),
                    child: Text(
                      _isEditing ? 'Save' : 'Create',
                      style: AppTheme.headline.copyWith(
                        fontSize: 14,
                        color: AppTheme.systemBackground,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Primary display chat title with live color dot
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: selectedColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const Key('chat_editor_name_input'),
                      controller: _nameController,
                      autofocus: !_isEditing,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppBrand.isNow
                          ? AppTheme.editorialItalic.copyWith(
                              fontSize: 34,
                              height: 1.08,
                            )
                          : AppTheme.largeTitle.copyWith(
                              fontSize: 28,
                              letterSpacing: -0.75,
                              height: 1.12,
                            ),
                      decoration: InputDecoration(
                        hintText: 'Study, Running, Piano…',
                        hintStyle: (AppBrand.isNow
                                ? AppTheme.editorialItalic.copyWith(
                                    fontSize: 34,
                                    height: 1.08,
                                  )
                                : AppTheme.largeTitle.copyWith(
                                    fontSize: 28,
                                    letterSpacing: -0.75,
                                    height: 1.12,
                                  ))
                            .copyWith(color: AppTheme.labelTertiary),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),

              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: AppTheme.caption1.copyWith(color: AppTheme.systemRed),
                ),
              ],

              const SizedBox(height: 8),

              // Description / Bio input (flush left rail)
              TextField(
                key: const Key('chat_editor_bio_input'),
                controller: _bioController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 3,
                style: AppTheme.body.copyWith(
                  fontSize: 15,
                  color: AppTheme.labelSecondary,
                  height: 1.45,
                ),
                decoration: InputDecoration(
                  hintText: 'Add a short description or bio…',
                  hintStyle: AppTheme.body.copyWith(
                    fontSize: 15,
                    color: AppTheme.labelTertiary,
                    height: 1.45,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              ),

              const SizedBox(height: 18),
              Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
              const SizedBox(height: 20),

              // Color picker (occupied colors are locked & visually crossed out)
              Text(
                'COLOR',
                style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: GoogleCalendarColors.presets.map((opt) {
                  final occupied = _occupiedColorIds.contains(opt.id);
                  final selected = opt.id == _selectedColorId;
                  return Tooltip(
                    message: occupied ? '${opt.name} (in use)' : opt.name,
                    child: GestureDetector(
                      key: Key('chat_color_${opt.id}'),
                      onTap: occupied
                          ? null
                          : () => setState(() => _selectedColorId = opt.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: 34,
                        height: 34,
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected && !occupied
                                ? AppTheme.labelPrimary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: occupied
                                ? opt.color.withValues(alpha: 0.22)
                                : opt.color,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: occupied
                              ? Icon(
                                  CupertinoIcons.xmark,
                                  size: 12,
                                  color: AppTheme.labelTertiary
                                      .withValues(alpha: 0.85),
                                )
                              : null,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              // Daily goal selector (presets + manual Custom minutes)
              Text(
                'DAILY GOAL',
                style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ..._goalOptions.map((mins) {
                    final selected = !_usingCustomGoal && _selectedGoal == mins;
                    return GestureDetector(
                      key: Key('chat_goal_$mins'),
                      onTap: () => setState(() {
                        _selectedGoal = mins;
                        _usingCustomGoal = false;
                        _customGoalController.text = mins.toString();
                        _error = null;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppTheme.labelPrimary
                              : AppTheme.secondarySystemBackground,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(
                            color: selected
                                ? AppTheme.labelPrimary
                                : AppTheme.cardBorder,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          _formatGoalLabel(mins),
                          style: AppTheme.caption1.copyWith(
                            fontSize: 13,
                            fontFamily: selected
                                ? AppTheme.headingFont
                                : AppTheme.bodyFont,
                            fontWeight:
                                selected ? FontWeight.w500 : FontWeight.w400,
                            color: selected
                                ? AppTheme.systemBackground
                                : AppTheme.labelPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    );
                  }),
                  GestureDetector(
                    key: const Key('chat_goal_custom'),
                    onTap: () => setState(() {
                      _usingCustomGoal = true;
                      if (_customGoalController.text.trim().isEmpty) {
                        _customGoalController.text = _selectedGoal.toString();
                      }
                      _error = null;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _usingCustomGoal
                            ? AppTheme.labelPrimary
                            : AppTheme.secondarySystemBackground,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(
                          color: _usingCustomGoal
                              ? AppTheme.labelPrimary
                              : AppTheme.cardBorder,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        _usingCustomGoal
                            ? 'Custom · ${_formatGoalLabel(_selectedGoal)}'
                            : 'Custom',
                        style: AppTheme.caption1.copyWith(
                          fontSize: 13,
                          fontFamily: _usingCustomGoal
                              ? AppTheme.headingFont
                              : AppTheme.bodyFont,
                          fontWeight: _usingCustomGoal
                              ? FontWeight.w500
                              : FontWeight.w400,
                          color: _usingCustomGoal
                              ? AppTheme.systemBackground
                              : AppTheme.labelPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_usingCustomGoal) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('chat_goal_custom_input'),
                        controller: _customGoalController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: AppTheme.body.copyWith(
                          fontSize: 15.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: 'Minutes (5–480)',
                          hintStyle: AppTheme.body.copyWith(
                            fontSize: 15,
                            color: AppTheme.labelTertiary,
                          ),
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                          border: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: AppTheme.separator,
                              width: 0.75,
                            ),
                          ),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: AppTheme.separator,
                              width: 0.75,
                            ),
                          ),
                          focusedBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: AppTheme.labelPrimary,
                              width: 1,
                            ),
                          ),
                          filled: false,
                        ),
                        onChanged: (val) {
                          final parsed = int.tryParse(val.trim());
                          setState(() {
                            if (parsed != null &&
                                parsed >= 5 &&
                                parsed <= 480) {
                              _selectedGoal = parsed;
                            }
                            _error = null;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Builder(builder: (_) {
                      final parsed =
                          int.tryParse(_customGoalController.text.trim());
                      final valid =
                          parsed != null && parsed >= 5 && parsed <= 480;
                      return Text(
                        valid
                            ? '= ${_formatGoalLabel(parsed).toUpperCase()}'
                            : '5–480 MIN',
                        style: AppTheme.eyebrow.copyWith(
                          fontSize: 10.5,
                          color: valid
                              ? AppTheme.labelPrimary
                              : AppTheme.labelTertiary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      );
                    }),
                  ],
                ),
              ],

              const SizedBox(height: 24),

              // Timer style selector (Short blocks or Deep blocks + Stopwatch)
              Text(
                'TIMER BLOCKS',
                style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
              ),
              const SizedBox(height: 10),
              _TimerStyleOption(
                title: 'Short blocks + Stopwatch',
                subtitle: '10m · 20m · 30m · 40m · Stopwatch',
                selected: _selectedStyle == ChatTimerStyle.flexible,
                onTap: () =>
                    setState(() => _selectedStyle = ChatTimerStyle.flexible),
              ),
              const SizedBox(height: 8),
              _TimerStyleOption(
                title: 'Deep blocks + Stopwatch',
                subtitle: '25m · 45m · 60m · 90m · Stopwatch',
                selected: _selectedStyle == ChatTimerStyle.deep,
                onTap: () =>
                    setState(() => _selectedStyle = ChatTimerStyle.deep),
              ),

              const SizedBox(height: 24),

              // Dedicated Obsession focus section
              Text(
                'OBSESSION',
                style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                key: const Key('chat_obsession_toggle'),
                onTap: () => setState(() => _isObsession = !_isObsession),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.secondarySystemBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _isObsession
                          ? AppTheme.labelPrimary
                          : AppTheme.cardBorder,
                      width: _isObsession ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isObsession
                            ? CupertinoIcons.star_fill
                            : CupertinoIcons.star,
                        size: 18,
                        color: _isObsession
                            ? (AppBrand.isNow
                                ? AppTheme.nowOrange
                                : AppTheme.labelPrimary)
                            : AppTheme.labelTertiary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Primary obsession',
                              style: AppTheme.headline.copyWith(fontSize: 14.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isObsession
                                  ? 'Tracked for depth & Obsession Wrapped'
                                  : 'Mark as your #1 asymmetric focus',
                              style: AppTheme.caption1.copyWith(
                                color: AppTheme.labelSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isObsession)
                        Icon(
                          CupertinoIcons.checkmark_circle_fill,
                          size: 18,
                          color: AppTheme.labelPrimary,
                        ),
                    ],
                  ),
                ),
              ),

              if (_isEditing) ...[
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    key: const Key('chat_editor_delete_button'),
                    onPressed: _saving ? null : _confirmDelete,
                    icon: Icon(
                      CupertinoIcons.trash,
                      size: 16,
                      color: AppTheme.systemRed,
                    ),
                    label: Text(
                      'Delete chat',
                      style: AppTheme.footnote.copyWith(
                        color: AppTheme.systemRed,
                      ),
                    ),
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

class _TimerStyleOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _TimerStyleOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.secondarySystemBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.labelPrimary : AppTheme.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTheme.headline.copyWith(fontSize: 14.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTheme.caption1.copyWith(
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                CupertinoIcons.checkmark_circle_fill,
                size: 18,
                color: AppTheme.labelPrimary,
              ),
          ],
        ),
      ),
    );
  }
}
