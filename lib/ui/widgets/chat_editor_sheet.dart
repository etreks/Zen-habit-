import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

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
  bool _timerStyleTouched = false;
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
      if (_isEditing) {
        final habit = widget.existingHabit!;
        final updatedPresets = (habit.type == 'timed' && _timerStyleTouched)
            ? DefaultHabits.presetsForStyle(
                _selectedStyle,
                goal: _selectedGoal,
              )
            : null;
        await widget.db.updateHabitDetails(
          id: habit.id,
          name: name,
          purpose: bio,
          goal: _selectedGoal,
          defaultSessionTitle: name,
          calendarColorId: _selectedColorId,
          presets: updatedPresets,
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
        final presets = DefaultHabits.presetsForStyle(
          _selectedStyle,
          goal: _selectedGoal,
        );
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
      if (!mounted) return;
      setState(() => _saving = true);
      final active = await widget.db.getActiveOrKeepGoingSession(habit.id);
      if (active != null) {
        await NotificationService.instance.cancelSessionNotification(active.id);
      }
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
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + bottomInset),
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

              // Quiet secondary label + Save/Create pill
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'Edit chat' : 'New chat',
                      key: const Key('chat_editor_eyebrow'),
                      style: AppTheme.subheadline.copyWith(
                        fontSize: 13,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ),
                  ZenPressable(
                    onTap: _saving ? null : _save,
                    pressedScale: 0.95,
                    child: Container(
                      key: const Key('chat_editor_save_button'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 9.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.labelPrimary,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        _isEditing ? 'Save' : 'Create',
                        style: AppTheme.body.copyWith(
                          fontSize: 14,
                          color: AppTheme.systemBackground,
                        ),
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
                    width: 12,
                    height: 12,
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
                              fontSize: 26,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.65,
                              height: 1.1,
                            ),
                      decoration: InputDecoration(
                        hintText: 'Study, Running, Piano…',
                        hintStyle: (AppBrand.isNow
                                ? AppTheme.editorialItalic.copyWith(
                                    fontSize: 34,
                                    height: 1.08,
                                  )
                                : AppTheme.largeTitle.copyWith(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: -0.65,
                                    height: 1.1,
                                  ))
                            .copyWith(color: AppTheme.labelSecondary),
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
                    color: AppTheme.labelSecondary,
                    height: 1.45,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              ),

              const SizedBox(height: 28),

              // Color picker (occupied colors dimmed via opacity only — NO crosses!)
              Text(
                'Color',
                style: AppTheme.subheadline.copyWith(
                  fontSize: 13,
                  color: AppTheme.labelSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: GoogleCalendarColors.presets.map((opt) {
                  final occupied = _occupiedColorIds.contains(opt.id);
                  final selected = opt.id == _selectedColorId;
                  return Tooltip(
                    message: opt.name,
                    child: GestureDetector(
                      key: Key('chat_color_${opt.id}'),
                      onTap: occupied
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedColorId = opt.id);
                            },
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 160),
                              opacity: occupied ? 0.22 : 1.0,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 160),
                                scale: selected && !occupied ? 1.06 : 1.0,
                                child: ClipOval(
                                  child: SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Color.lerp(
                                                  opt.color,
                                                  Colors.white,
                                                  0.03,
                                                )!,
                                                opt.color,
                                                Color.lerp(
                                                  opt.color,
                                                  Colors.black,
                                                  0.07,
                                                )!,
                                              ],
                                              stops: const [0.0, 0.42, 1.0],
                                            ),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.11),
                                              width: 0.65,
                                            ),
                                          ),
                                        ),
                                        const ZenFrostedGrainOverlay(
                                          opacity: 0.9,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (selected && !occupied)
                              Positioned(
                                right: -2,
                                top: -2,
                                child: Container(
                                  width: 15,
                                  height: 15,
                                  decoration: BoxDecoration(
                                    color: AppTheme.systemBackground,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppTheme.cardBorderStrong,
                                      width: 0.75,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    CupertinoIcons.checkmark,
                                    size: 9,
                                    color: AppTheme.labelPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 28),

              // Daily goal selector (balanced presets + manual Custom minutes)
              Text(
                'Daily goal',
                style: AppTheme.subheadline.copyWith(
                  fontSize: 13,
                  color: AppTheme.labelSecondary,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 8.0;
                  final cellWidth = (constraints.maxWidth - gap * 2) / 3;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final mins in _goalOptions)
                        SizedBox(
                          width: cellWidth,
                          child: _GoalPill(
                            key: Key('chat_goal_$mins'),
                            label: _formatGoalLabel(mins),
                            selected:
                                !_usingCustomGoal && _selectedGoal == mins,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _selectedGoal = mins;
                                _usingCustomGoal = false;
                                _customGoalController.text = mins.toString();
                                _error = null;
                              });
                            },
                          ),
                        ),
                      SizedBox(
                        width: constraints.maxWidth,
                        child: _GoalPill(
                          key: const Key('chat_goal_custom'),
                          label: _usingCustomGoal
                              ? 'Custom · ${_formatGoalLabel(_selectedGoal)}'
                              : 'Custom',
                          selected: _usingCustomGoal,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _usingCustomGoal = true;
                              if (_customGoalController.text.trim().isEmpty) {
                                _customGoalController.text =
                                    _selectedGoal.toString();
                              }
                              _error = null;
                            });
                          },
                        ),
                      ),
                    ],
                  );
                },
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
                            color: AppTheme.labelSecondary,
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
                        valid ? '= ${_formatGoalLabel(parsed)}' : '5–480 min',
                        style: AppTheme.caption1.copyWith(
                          fontSize: 12.5,
                          color: valid
                              ? AppTheme.labelPrimary
                              : AppTheme.labelSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      );
                    }),
                  ],
                ),
              ],

              if (!_isEditing || widget.existingHabit!.type == 'timed') ...[
                const SizedBox(height: 28),

                // Timer style selector (lineless Row 8)
                Text(
                  'Timer blocks',
                  style: AppTheme.subheadline.copyWith(
                    fontSize: 13,
                    color: AppTheme.labelSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                _TimerStyleOption(
                  title: 'Short blocks + Stopwatch',
                  subtitle: '10m · 20m · 30m · 40m · Stopwatch',
                  selected: _selectedStyle == ChatTimerStyle.flexible,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedStyle = ChatTimerStyle.flexible;
                      _timerStyleTouched = true;
                    });
                  },
                ),
                const SizedBox(height: 4),
                _TimerStyleOption(
                  title: 'Deep blocks + Stopwatch',
                  subtitle: '25m · 45m · 60m · 90m · Stopwatch',
                  selected: _selectedStyle == ChatTimerStyle.deep,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedStyle = ChatTimerStyle.deep;
                      _timerStyleTouched = true;
                    });
                  },
                ),
              ],

              const SizedBox(height: 16),

              // Clean unboxed Pin chat toggle row (Row 8)
              GestureDetector(
                key: const Key('chat_obsession_toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _isObsession = !_isObsession);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pin chat',
                              style: AppTheme.headline.copyWith(fontSize: 15),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isObsession
                                  ? 'Pinned on Home & Weekly Wrap-Up'
                                  : 'Pin on Home & Weekly Wrap-Up',
                              style: AppTheme.caption1.copyWith(
                                color: AppTheme.labelSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        width: 46,
                        height: 26,
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: _isObsession
                              ? AppTheme.labelPrimary
                              : AppTheme.quaternarySystemFill,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        alignment: _isObsession
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 21,
                          height: 21,
                          decoration: BoxDecoration(
                            color: AppTheme.systemBackground,
                            shape: BoxShape.circle,
                          ),
                        ),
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

class _GoalPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GoalPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ZenPressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.labelPrimary
              : AppTheme.tertiarySystemBackground,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          label,
          style: AppTheme.caption1.copyWith(
            fontFamily: selected ? AppTheme.headingFont : AppTheme.bodyFont,
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
            color: selected ? AppTheme.systemBackground : AppTheme.labelSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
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
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTheme.body.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTheme.caption1.copyWith(
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: selected ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 160),
              child: Icon(
                CupertinoIcons.checkmark,
                size: 16,
                color: AppTheme.labelPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
