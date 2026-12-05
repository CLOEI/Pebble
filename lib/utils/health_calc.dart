/// Pure calculation helpers for the formulas documented in the manuscript
/// (Eq. 1-4 and the EXP/level rule). No Flutter or storage dependencies, so
/// everything here can be unit tested directly.
library;

/// Adult BMI classes for Asians (WHO Asia-Pacific 2000, adopted by
/// KMK 509/2025, Table 3.1).
enum BmiCategory {
  underweight('Underweight'),
  normal('Normal'),
  overweight('Overweight'),
  obesityI('Obesity I'),
  obesityII('Obesity II');

  const BmiCategory(this.label);
  final String label;
}

class HealthCalc {
  const HealthCalc._();

  // ── Eq. 1: BMI ───────────────────────────────────────────────────────────

  /// BMI = W / (H / 100)^2, with W in kg and H in cm.
  static double bmi({required double weightKg, required double heightCm}) {
    final m = heightCm / 100;
    return weightKg / (m * m);
  }

  /// Classifies a BMI value. The cut-offs are published to one decimal, so the
  /// value is rounded to one decimal first; this keeps the class consistent
  /// with the number shown to the user (e.g. 22.96 is displayed and classified
  /// as 23.0).
  ///   < 18.5 underweight, 18.5-22.9 normal, 23.0-24.9 overweight,
  ///   25.0-29.9 obesity I, >= 30.0 obesity II.
  static BmiCategory classifyBmi(double bmi) {
    final v = (bmi * 10).round() / 10;
    if (v < 18.5) return BmiCategory.underweight;
    if (v < 23.0) return BmiCategory.normal;
    if (v < 25.0) return BmiCategory.overweight;
    if (v < 30.0) return BmiCategory.obesityI;
    return BmiCategory.obesityII;
  }

  // ── Eq. 2: Broca ideal body weight ───────────────────────────────────────

  /// IBW (kg) = H (cm) - 100. Shown only when BMI is outside the normal range.
  static double idealBodyWeightKg(double heightCm) => heightCm - 100;

  static bool showWeightSuggestion(BmiCategory category) =>
      category != BmiCategory.normal;

  // ── Eq. 3: Mifflin-St Jeor resting energy expenditure ────────────────────

  /// REE (kcal/day) = 10 W + 6.25 H - 5 A + s, with s = +5 (men), -161 (women).
  static double ree({
    required bool isMale,
    required double weightKg,
    required double heightCm,
    required int ageYears,
  }) {
    return 10 * weightKg +
        6.25 * heightCm -
        5 * ageYears +
        (isMale ? 5 : -161);
  }

  // ── Eq. 4: daily energy target ───────────────────────────────────────────

  /// Physical activity level applied to REE (sedentary baseline; planned
  /// exercise is tracked separately through Eq. 5).
  static const double pal = 1.2;

  /// Daily deficit (kcal) applied when BMI is in the obesity range (>= 25).
  static const int obesityDeficitKcal = 500;

  /// Lower bound for the displayed target (kcal/day).
  static const int minTargetKcal = 1200;

  /// E_target = REE x PAL - delta, rounded to whole kcal and never below
  /// [minTargetKcal].
  static int dailyEnergyTarget({
    required bool isMale,
    required double weightKg,
    required double heightCm,
    required int ageYears,
  }) {
    final r = ree(
      isMale: isMale,
      weightKg: weightKg,
      heightCm: heightCm,
      ageYears: ageYears,
    );
    final category = classifyBmi(bmi(weightKg: weightKg, heightCm: heightCm));
    final delta = (category == BmiCategory.obesityI ||
            category == BmiCategory.obesityII)
        ? obesityDeficitKcal
        : 0;
    final target = (r * pal - delta).round();
    return target < minTargetKcal ? minTargetKcal : target;
  }

  /// Eq. 4 for a profile map as returned by `UserStorage.load()`
  /// (`gender` 1 = male, 0 = female; `age`, `weight`, `height` as ints).
  static int dailyEnergyTargetFor(Map<String, dynamic> profile) {
    return dailyEnergyTarget(
      isMale: profile['gender'] == 1,
      weightKg: (profile['weight'] as int).toDouble(),
      heightCm: (profile['height'] as int).toDouble(),
      ageYears: profile['age'] as int,
    );
  }

  // ── EXP and level ────────────────────────────────────────────────────────

  /// Each completed exercise task grants one EXP.
  static const int expPerTask = 1;

  /// EXP needed to advance one level.
  static const int expPerLevel = 10;

  static int levelFor(int exp) => exp ~/ expPerLevel + 1;

  static int expInLevel(int exp) => exp % expPerLevel;

  // ── Avatar unlocks ───────────────────────────────────────────────────────

  static const int totalPebbles = 12;

  /// Pebbles 0..4 are available from level 1; every further level unlocks the
  /// next one, up to [totalPebbles].
  static const int defaultUnlockedPebbles = 5;

  /// Indices of the Pebbles unlocked at [level] (0-based, ascending).
  static Set<int> pebblesUnlockedAt(int level) {
    final count = (defaultUnlockedPebbles + level - 1).clamp(
      defaultUnlockedPebbles,
      totalPebbles,
    );
    return {for (var i = 0; i < count; i++) i};
  }
}
