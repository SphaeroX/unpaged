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

    test('word groups are off and the visual span unknown by default', () {
      expect(ExperimentalSettings.defaults.wordGroups, isFalse);
      expect(ExperimentalSettings.defaults.visualSpan, isNull);
      expect(ExperimentalSettings.defaults.spanFontSize, isNull);
    });

    test('word groups and the measured visual span are kept', () {
      final s = ExperimentalSettings.defaults.copyWith(
        wordGroups: true,
        visualSpan: 17,
        spanFontSize: 18,
      );
      expect(s.wordGroups, isTrue);
      expect(s.visualSpan, 17);
      expect(s.spanFontSize, 18);
      expect(ExperimentalSettings.fromMap(s.toMap()), s);
      expect(s, isNot(ExperimentalSettings.defaults));
      expect(s.hashCode, isNot(ExperimentalSettings.defaults.hashCode));
    });

    test('a broken or impossible visual span counts as not measured', () {
      final broken = ExperimentalSettings.fromMap(const {
        'wordGroups': 'yes',
        'span': 'wide',
        'spanFont': 'big',
      });
      expect(broken, ExperimentalSettings.defaults);
      expect(
        ExperimentalSettings.fromMap(const {'span': '0'}).visualSpan,
        isNull,
      );
    });

    test('word groups need a measured visual span', () {
      final noSpan = ExperimentalSettings.defaults.copyWith(wordGroups: true);
      expect(noSpan.useWordGroups, isFalse);
      expect(noSpan.copyWith(visualSpan: 12).useWordGroups, isTrue);
      expect(
        noSpan.copyWith(visualSpan: 12, wordGroups: false).useWordGroups,
        isFalse,
      );
    });

    test('the anchor ratio of word groups is kept within 30 to 50 %', () {
      expect(ExperimentalSettings.defaults.groupAnchorRatio, 0.35);
      final s = ExperimentalSettings.defaults.copyWith(groupAnchorRatio: 0.45);
      expect(s.groupAnchorRatio, 0.45);
      expect(ExperimentalSettings.fromMap(s.toMap()), s);
      expect(s, isNot(ExperimentalSettings.defaults));
      expect(
        ExperimentalSettings.defaults
            .copyWith(groupAnchorRatio: 0.9)
            .groupAnchorRatio,
        0.5,
      );
      expect(
        ExperimentalSettings.defaults
            .copyWith(groupAnchorRatio: 0.1)
            .groupAnchorRatio,
        0.3,
      );
      expect(
        ExperimentalSettings.fromMap(const {'anchorRatio': 'x'}),
        ExperimentalSettings.defaults,
      );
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
