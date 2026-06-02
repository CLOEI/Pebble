import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/user_storage.dart';
import '../services/snack_repository.dart';
import '../services/workout_repository.dart';
import '../workout_detail_page.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  Map<String, dynamic>? _userData;
  Set<String> _activeDays = {};
  DateTime? _ftueDate;
  int _exp = 0;
  int _currentWeekPage = 0;
  late final PageController _weekController;

  int _kcalConsumed = 0;
  int _kcalBurned = 0;
  bool _todayCompleted = false;

  static const _expPerLevel = 500;
  static const _kcalLimit = 3000;
  static const _burnGoal = 2000;
  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static const _quickSnackIds = ['SNK-017', 'SNK-012', 'SNK-046'];

  List<Snack> _quickSelections = [];
  List<Snack> _allSnacks = [];
  List<Exercise> _pendingTasks = [];

  @override
  void initState() {
    super.initState();
    _weekController = PageController();
    _loadData();
    UserStorage.changes.addListener(_onStorageChanged);
  }

  void _onStorageChanged() => _loadData();

  @override
  void dispose() {
    UserStorage.changes.removeListener(_onStorageChanged);
    _weekController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final userData = await UserStorage.load();
    final activeDays = await UserStorage.getActiveDays();
    final ftueDateStr = await UserStorage.getFtueDate();
    final exp = await UserStorage.getExp();
    final today = DateTime.now();
    final kcalConsumed = await UserStorage.getKcalConsumed(today);
    final kcalBurned = await UserStorage.getKcalBurned(today);
    final todayCompleted = await UserStorage.wasCelebrated(today);
    final allSnacks = await SnackRepository.loadAll();
    final exercises = await WorkoutRepository.loadExercises();
    final plans = await WorkoutRepository.loadPlan();
    final workoutLog = await UserStorage.getWorkoutLog(today);

    final snackById = {for (final s in allSnacks) s.id: s};
    final quickSnacks = _quickSnackIds
        .map((id) => snackById[id])
        .where((s) => s != null)
        .cast<Snack>()
        .toList();

    final ftueDate = ftueDateStr != null
        ? DateTime.parse(ftueDateStr)
        : DateTime.now();
    final weekCount = _weekCount(ftueDate);

    final workoutWeek = WorkoutRepository.currentWeek(ftueDate);
    final plan = WorkoutRepository.planForWeek(plans, workoutWeek);
    final todayExercises =
        WorkoutRepository.exercisesByIds(exercises, plan.exerciseIds);
    final doneIds = workoutLog.map((w) => w['exerciseId'] as String).toSet();
    final pending =
        todayExercises.where((e) => !doneIds.contains(e.id)).take(2).toList();

    setState(() {
      _userData = userData;
      _activeDays = activeDays;
      _ftueDate = ftueDate;
      _exp = exp;
      _currentWeekPage = weekCount - 1;
      _kcalConsumed = kcalConsumed;
      _kcalBurned = kcalBurned;
      _todayCompleted = todayCompleted;
      _quickSelections = quickSnacks;
      _allSnacks = allSnacks;
      _pendingTasks = pending;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_weekController.hasClients && weekCount > 1) {
        _weekController.jumpToPage(weekCount - 1);
      }
    });
  }

  // ── Streak helpers ────────────────────────────────────────────────────────

  String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DateTime _mondayOf(DateTime d) =>
      DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

  int _weekCount(DateTime ftueDate) {
    final ftueMonday = _mondayOf(ftueDate);
    final currentMonday = _mondayOf(DateTime.now());
    return (currentMonday.difference(ftueMonday).inDays ~/ 7) + 1;
  }

  DateTime _mondayForPage(int page) {
    if (_ftueDate == null) return _mondayOf(DateTime.now());
    final ftueMonday = _mondayOf(_ftueDate!);
    return ftueMonday.add(Duration(days: page * 7));
  }

  int get _currentStreak {
    int streak = 0;
    DateTime d = DateTime.now();
    while (_activeDays.contains(_dateKey(d))) {
      streak++;
      d = d.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get _longestStreak {
    if (_activeDays.isEmpty) return 0;
    final sorted = _activeDays.toList()..sort();
    int longest = 1, current = 1;
    for (int i = 1; i < sorted.length; i++) {
      final prev = DateTime.parse(sorted[i - 1]);
      final curr = DateTime.parse(sorted[i]);
      if (curr.difference(prev).inDays == 1) {
        current++;
        if (current > longest) longest = current;
      } else {
        current = 1;
      }
    }
    return longest;
  }

  int get _level => (_exp ~/ _expPerLevel) + 1;
  int get _expInLevel => _exp % _expPerLevel;

  Future<void> _openExercise(Exercise ex) async {
    final weight = (_userData?['weight'] as int?) ?? 70;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            WorkoutDetailPage(exercise: ex, weightKg: weight),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_userData == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF5BA3D9),
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    final weekCount = _weekCount(_ftueDate!);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background
          Image.asset('assets/Sky.png', fit: BoxFit.cover),
          Align(
            alignment: Alignment.bottomCenter,
            child: Image.asset(
              'assets/Hill.png',
              fit: BoxFit.fitWidth,
              width: double.infinity,
            ),
          ),
          // Content
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Streak title
                  Center(
                    child: Text(
                      'Streak',
                      style: GoogleFonts.jersey20(
                        fontSize: 28,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Week calendar
                  SizedBox(
                    height: 100,
                    child: PageView.builder(
                      controller: _weekController,
                      itemCount: weekCount,
                      onPageChanged: (p) =>
                          setState(() => _currentWeekPage = p),
                      itemBuilder: (context, page) {
                        final monday = _mondayForPage(page);
                        return _buildWeek(monday);
                      },
                    ),
                  ),
                  // Page dots
                  if (weekCount > 1) ...[
                    const SizedBox(height: 8),
                    Center(child: _buildDots(weekCount)),
                  ],
                  const SizedBox(height: 20),
                  // Character card
                  _buildCharacterCard(),
                  const SizedBox(height: 16),
                  // Kcal left card
                  _buildKcalLeftCard(),
                  const SizedBox(height: 16),
                  // Kcal burned card
                  _buildKcalBurnedCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Week row ──────────────────────────────────────────────────────────────

  Widget _buildWeek(DateTime monday) {
    final today = DateTime.now();
    final todayKey = _dateKey(today);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final day = monday.add(Duration(days: i));
        final key = _dateKey(day);
        final isToday = key == todayKey;
        final isFuture = day.isAfter(today);
        final isBeforeFtue =
            _ftueDate != null && day.isBefore(_ftueDate!) && !isToday;
        final isActive =
            _activeDays.contains(key) || (isToday && _todayCompleted);

        return _buildDayCell(
          label: _dayLabels[i],
          date: day.day,
          isToday: isToday,
          isFuture: isFuture,
          isBeforeFtue: isBeforeFtue,
          isActive: isActive,
        );
      }),
    );
  }

  Widget _buildDayCell({
    required String label,
    required int date,
    required bool isToday,
    required bool isFuture,
    required bool isBeforeFtue,
    required bool isActive,
  }) {
    final showPebble =
        !isFuture && !isBeforeFtue && (!isToday || isActive);

    return SizedBox(
      width: 44,
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 44,
            height: 76,
            decoration: isToday
                ? BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white, width: 1.5),
                  )
                : null,
            child: showPebble
                ? Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Positioned(
                        bottom: 0,
                        child: Image.asset(
                          isActive
                              ? 'assets/streak-continue.png'
                              : 'assets/streak-lose.png',
                          width: 44,
                          fit: BoxFit.fitWidth,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '$date',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isActive ? Colors.white : Colors.white70,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Text(
                      '$date',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            isToday ? FontWeight.bold : FontWeight.w400,
                        color: isFuture || isBeforeFtue
                            ? Colors.white38
                            : Colors.white,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ── Page dots ─────────────────────────────────────────────────────────────

  Widget _buildDots(int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final active = i == _currentWeekPage;
        return Container(
          width: active ? 16 : 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: active
                ? Colors.white
                : Colors.white.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(50),
          ),
        );
      }),
    );
  }

  // ── Character card ────────────────────────────────────────────────────────

  Widget _buildCharacterCard() {
    final name = _userData!['name'] as String? ?? 'Rocky';
    final pebble = _userData!['pebbleIndex'] as int? ?? 0;
    final expression = _userData!['expressionIndex'] as int? ?? 0;
    final weight = _userData!['weight'] as int? ?? 0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // White card — pushed down to leave room for pebble overflow
        Container(
          margin: const EdgeInsets.only(top: 64),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(124, 16, 16, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'Rocky' : name,
                            style: GoogleFonts.jersey20(
                              fontSize: 36,
                              color: Colors.black,
                              height: 1.0,
                            ),
                          ),
                          Text(
                            'Level ${_level.toString().padLeft(2, '0')}',
                            style: GoogleFonts.jersey20(
                              fontSize: 18,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Weight tag — two lines
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5A623),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$weight kg ↓',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Weight',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _buildExpBar(),
            ],
          ),
        ),
        // Pebble — overflows above the card
        Positioned(
          top: -10,
          left: 8,
          child: SizedBox(
            width: 120,
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Image.asset(
                  'assets/Pebbles with Leg/${pebble + 1}.png',
                  fit: BoxFit.contain,
                ),
                FractionallySizedBox(
                  widthFactor: 0.6,
                  heightFactor: 0.6,
                  child: Image.asset(
                    'assets/Expression/${expression + 1}.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Streak stats — above the card, right of the pebble
        Positioned(
          top: 8,
          left: 136,
          right: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildStat('$_longestStreak days', 'Longest'),
              Container(
                width: 1,
                height: 36,
                color: Colors.white.withValues(alpha: 0.5),
                margin: const EdgeInsets.symmetric(horizontal: 20),
              ),
              _buildStat('$_currentStreak days', 'Current'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStat(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  // ── Kcal left card ────────────────────────────────────────────────────────

  Widget _buildKcalLeftCard() {
    final kcalLeft = _kcalLimit - _kcalConsumed;
    return _buildKcalCard(
      number: kcalLeft,
      total: _kcalLimit,
      label: 'kcal left',
      onAdd: (v) => UserStorage.addConsumption(name: 'Manual', kcal: v),
      onAddTap: () => _showSnackPickerSheet(context),
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Selection for your next meal',
            style: GoogleFonts.inter(fontSize: 13, color: Colors.black45),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: _quickSelections.map((item) {
              return GestureDetector(
                onTap: () => UserStorage.addConsumption(
                  name: item.name,
                  kcal: item.kcal,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.15),
                    ),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.name,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${item.kcal} kcal',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Kcal burned card ──────────────────────────────────────────────────────

  Widget _buildKcalBurnedCard() {
    return _buildKcalCard(
      number: _kcalBurned,
      total: _burnGoal,
      label: 'kcal burned',
      onAdd: (v) => UserStorage.addWorkout(
        exerciseId: 'CUSTOM',
        name: 'Manual',
        durationSec: 0,
        kcal: v,
        expGain: v,
      ),
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Complete the task before it expire !',
            style: GoogleFonts.inter(fontSize: 13, color: Colors.black45),
          ),
          const SizedBox(height: 10),
          if (_pendingTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'All workouts done for today',
                style: GoogleFonts.inter(
                    fontSize: 13, color: Colors.black45),
              ),
            )
          else
            ..._pendingTasks.map((ex) {
              final weight = (_userData?['weight'] as int?) ?? 70;
              final expGain = ex.kcalForWeight(weight);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => _openExercise(ex),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.1),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.name,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                              Text(
                                ex.detail,
                                style: GoogleFonts.inter(
                                    fontSize: 11, color: Colors.black45),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(50),
                          ),
                          child: Text(
                            '$expGain Exp',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildKcalCard({
    required int number,
    required int total,
    required String label,
    required void Function(int) onAdd,
    required Widget bottom,
    VoidCallback? onAddTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '$number',
                        style: GoogleFonts.jersey20(
                          fontSize: 64,
                          color: const Color(0xFFF5A623),
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '/ $total',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              color: Colors.black45,
                            ),
                          ),
                          Text(
                            label,
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onAddTap ?? () => _showAddDialog(
                    context: context,
                    title: 'Add $label',
                    onAdd: onAdd,
                  ),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.add, color: Colors.white, size: 28),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEEEEEE)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: bottom,
          ),
        ],
      ),
    );
  }

  void _showSnackPickerSheet(BuildContext context) {
    final searchController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final query = searchController.text.toLowerCase();
          final filtered = query.isEmpty
              ? _allSnacks
              : _allSnacks
                  .where((s) => s.name.toLowerCase().contains(query))
                  .toList();

          return DraggableScrollableSheet(
            initialChildSize: 0.65,
            minChildSize: 0.4,
            maxChildSize: 0.92,
            expand: false,
            builder: (_, scrollController) => Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Add a snack',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: searchController,
                    onChanged: (_) => setSheetState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search snacks...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.15)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.15)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final snack = filtered[i];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        title: Text(
                          snack.name,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          snack.category,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.black45,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${snack.kcal} kcal',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.add, color: Colors.white, size: 18),
                            ),
                          ],
                        ),
                        onTap: () {
                          UserStorage.addConsumption(name: snack.name, kcal: snack.kcal);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAddDialog({
    required BuildContext context,
    required String title,
    required void Function(int) onAdd,
  }) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: GoogleFonts.inter(fontSize: 16)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'Enter kcal',
            suffixText: 'kcal',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final v = int.tryParse(controller.text);
              if (v != null && v > 0) onAdd(v);
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildExpBar() {
    final progress = (_expInLevel / _expPerLevel).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.maxWidth;
          final filledWidth = totalWidth * progress;

          return SizedBox(
            height: 32,
            child: Stack(
              children: [
                // Background — full blue pill
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF5BA3D9),
                    borderRadius: BorderRadius.circular(50),
                  ),
                ),
                // Fill — yellow pill, no text
                Container(
                  width: filledWidth,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5A623),
                    borderRadius: BorderRadius.circular(50),
                  ),
                ),
                // Labels — always absolutely positioned over the bar
                Positioned(
                  left: 16,
                  top: 0,
                  bottom: 0,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$_expInLevel Exp',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 0,
                  bottom: 0,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_expPerLevel Exp',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.card_giftcard_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
