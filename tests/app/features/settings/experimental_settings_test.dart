import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/data/settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';

void main() {
  group('ExperimentalSettings', () {
    test('speed reading is off by default, at 300 words per minute', () {
      expect(ExperimentalSettings.defaults.speedReading, isFalse);
      expect(ExperimentalSettings.defaults.wordsPerMinute, 300);
    });

    test('focus breaks are on by default and are kept', () {
      expect(ExperimentalSettings.defaults.focusBreaks, isTrue);
      final off = ExperimentalSettings.defaults.copyWith(focusBreaks: false);
      expect(off.focusBreaks, isFalse);
      expect(ExperimentalSettings.fromMap(off.toMap()), off);
    });

    test('the reading speed moves in steps of 50 between 100 and 1000', () {
      const s = ExperimentalSettings.defaults;
      expect(s.faster().wordsPerMinute, 350);
      expect(s.slower().wordsPerMinute, 250);
      expect(s.copyWith(wordsPerMinute: 5000).wordsPerMinute, 1000);
      expect(s.copyWith(wordsPerMinute: 10).wordsPerMinute, 100);
    });

    test('unknown or broken values fall back to the defaults', () {
      expect(
        ExperimentalSettings.fromMap(const {
          'speedReading': 'x',
          'wpm': 'fast',
        }),
        ExperimentalSettings.defaults,
      );
      expect(
        ExperimentalSettings.fromMap(const {
          'speedReading': 'true',
          'wpm': '450',
        }),
        const ExperimentalSettings(speedReading: true, wordsPerMinute: 450),
      );
    });
  });

  group('ExperimentalSettingsRepository', () {
    test('loads defaults from an empty database', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      expect(
        await ExperimentalSettingsRepository(db).load(),
        ExperimentalSettings.defaults,
      );
    });

    test(
      'saved settings survive reopening, beside the reader settings',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        const saved = ExperimentalSettings(
          speedReading: true,
          wordsPerMinute: 500,
        );
        final reader = ReaderSettings.defaults.biggerFont();
        await SettingsRepository(db).save(reader);

        await ExperimentalSettingsRepository(db).save(saved);

        expect(await ExperimentalSettingsRepository(db).load(), saved);
        expect(await SettingsRepository(db).load(), reader);
      },
    );
  });
}
