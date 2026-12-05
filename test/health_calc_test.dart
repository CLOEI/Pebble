import 'package:flutter_test/flutter_test.dart';
import 'package:pebbles/utils/health_calc.dart';

void main() {
  group('BMI (Eq. 1)', () {
    test('computes weight / height^2', () {
      expect(HealthCalc.bmi(weightKg: 74, heightCm: 200), closeTo(18.5, 1e-9));
      expect(HealthCalc.bmi(weightKg: 70, heightCm: 170), closeTo(24.22, 0.01));
    });

    test('classifies Asia-Pacific cut-offs at the boundaries', () {
      const cases = <(double, BmiCategory)>[
        (18.4, BmiCategory.underweight),
        (18.5, BmiCategory.normal),
        (22.9, BmiCategory.normal),
        (23.0, BmiCategory.overweight),
        (24.9, BmiCategory.overweight),
        (25.0, BmiCategory.obesityI),
        (29.9, BmiCategory.obesityI),
        (30.0, BmiCategory.obesityII),
      ];
      for (final (bmi, expected) in cases) {
        expect(HealthCalc.classifyBmi(bmi), expected, reason: 'BMI $bmi');
      }
    });

    test('classifies the value that is displayed (one decimal)', () {
      expect(HealthCalc.classifyBmi(22.96), BmiCategory.overweight); // 23.0
      expect(HealthCalc.classifyBmi(24.96), BmiCategory.obesityI); // 25.0
      expect(HealthCalc.classifyBmi(18.46), BmiCategory.normal); // 18.5
      expect(HealthCalc.classifyBmi(18.44), BmiCategory.underweight); // 18.4
    });

    test('weight suggestion hidden only for normal BMI', () {
      expect(HealthCalc.showWeightSuggestion(BmiCategory.normal), isFalse);
      for (final c in BmiCategory.values.where((c) => c != BmiCategory.normal)) {
        expect(HealthCalc.showWeightSuggestion(c), isTrue);
      }
    });
  });

  group('Broca (Eq. 2)', () {
    test('ideal weight is height - 100', () {
      expect(HealthCalc.idealBodyWeightKg(170), 70);
      expect(HealthCalc.idealBodyWeightKg(160), 60);
    });
  });

  group('Mifflin-St Jeor (Eq. 3)', () {
    test('men: 10W + 6.25H - 5A + 5', () {
      // 700 + 1062.5 - 120 + 5
      expect(
        HealthCalc.ree(isMale: true, weightKg: 70, heightCm: 170, ageYears: 24),
        closeTo(1647.5, 1e-9),
      );
    });

    test('women: 10W + 6.25H - 5A - 161', () {
      // 600 + 1000 - 125 - 161
      expect(
        HealthCalc.ree(
            isMale: false, weightKg: 60, heightCm: 160, ageYears: 25),
        closeTo(1314, 1e-9),
      );
    });

    test('male and female differ by 166 kcal for identical inputs', () {
      final m = HealthCalc.ree(
          isMale: true, weightKg: 80, heightCm: 175, ageYears: 30);
      final f = HealthCalc.ree(
          isMale: false, weightKg: 80, heightCm: 175, ageYears: 30);
      expect(m - f, closeTo(166, 1e-9));
    });
  });

  group('Daily energy target (Eq. 4)', () {
    test('applies PAL and no deficit when BMI is below 25', () {
      // BMI 24.2 (overweight): 1647.5 * 1.2 = 1977
      expect(
        HealthCalc.dailyEnergyTarget(
            isMale: true, weightKg: 70, heightCm: 170, ageYears: 24),
        1977,
      );
    });

    test('subtracts the deficit when BMI >= 25', () {
      // BMI 31.1: REE = 1000 + 1062.5 - 120 + 5 = 1947.5; *1.2 - 500 = 1837
      expect(
        HealthCalc.dailyEnergyTarget(
            isMale: true, weightKg: 100, heightCm: 170, ageYears: 24),
        1837,
      );
    });

    test('never goes below the minimum target', () {
      expect(
        HealthCalc.dailyEnergyTarget(
            isMale: false, weightKg: 30, heightCm: 100, ageYears: 80),
        HealthCalc.minTargetKcal,
      );
    });

    test('reads the profile map (gender 1 = male)', () {
      final profile = {'gender': 1, 'age': 24, 'weight': 70, 'height': 170};
      expect(HealthCalc.dailyEnergyTargetFor(profile), 1977);
      expect(
        HealthCalc.dailyEnergyTargetFor({...profile, 'gender': 0}),
        lessThan(1977),
      );
    });
  });

  group('EXP and level', () {
    test('one EXP per completed task', () {
      expect(HealthCalc.expPerTask, 1);
    });

    test('level rises every expPerLevel EXP', () {
      const n = HealthCalc.expPerLevel;
      expect(HealthCalc.levelFor(0), 1);
      expect(HealthCalc.levelFor(n - 1), 1);
      expect(HealthCalc.levelFor(n), 2);
      expect(HealthCalc.levelFor(2 * n), 3);
      expect(HealthCalc.expInLevel(n - 1), n - 1);
      expect(HealthCalc.expInLevel(n), 0);
      expect(HealthCalc.expInLevel(n + 3), 3);
    });
  });

  group('Pebble unlocks', () {
    test('five Pebbles at level 1', () {
      expect(HealthCalc.pebblesUnlockedAt(1), {0, 1, 2, 3, 4});
    });

    test('one more Pebble per level, capped at 12', () {
      expect(HealthCalc.pebblesUnlockedAt(2), {0, 1, 2, 3, 4, 5});
      expect(HealthCalc.pebblesUnlockedAt(8).length, 12);
      expect(HealthCalc.pebblesUnlockedAt(50).length, HealthCalc.totalPebbles);
    });
  });
}
