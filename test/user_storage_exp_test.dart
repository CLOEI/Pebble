import 'package:flutter_test/flutter_test.dart';
import 'package:pebbles/services/user_storage.dart';
import 'package:pebbles/utils/health_calc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<void> _completeTask(String id) => UserStorage.addWorkout(
      exerciseId: id,
      name: id,
      durationSec: 60,
      kcal: 40,
      expGain: HealthCalc.expPerTask,
    );

void main() {
  setUpAll(() {
    // UserStorage keeps one SharedPreferencesAsync for the process, so the
    // in-memory platform is installed once and cleared between tests.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  setUp(() => SharedPreferencesAsync().clear());

  test('a completed task adds exactly one EXP', () async {
    await _completeTask('EX-001');
    expect(await UserStorage.getExp(), 1);
    await _completeTask('EX-002');
    expect(await UserStorage.getExp(), 2);
  });

  test('a manual kcal entry grants no EXP', () async {
    await UserStorage.addWorkout(
      exerciseId: 'CUSTOM',
      name: 'Manual',
      durationSec: 0,
      kcal: 500,
    );
    expect(await UserStorage.getExp(), 0);
    expect(await UserStorage.getKcalBurned(DateTime.now()), 500);
  });

  test('reaching level 2 unlocks the next Pebble', () async {
    expect(await UserStorage.getUnlockedPebbles(), {0, 1, 2, 3, 4});
    for (var i = 0; i < HealthCalc.expPerLevel - 1; i++) {
      await _completeTask('EX-001');
    }
    expect(await UserStorage.getUnlockedPebbles(), {0, 1, 2, 3, 4});
    await _completeTask('EX-001');
    expect(await UserStorage.getUnlockedPebbles(), {0, 1, 2, 3, 4, 5});
  });

  test('addExp also unlocks Pebbles and keeps earlier unlocks', () async {
    await UserStorage.addExp(HealthCalc.expPerLevel * 3);
    expect(await UserStorage.getUnlockedPebbles(), {0, 1, 2, 3, 4, 5, 6, 7});
  });
}
