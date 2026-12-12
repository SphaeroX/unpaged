import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';

/// Current experimental settings; every change is applied at once and
/// saved.
class ExperimentalSettingsController
    extends AsyncNotifier<ExperimentalSettings> {
  ExperimentalSettingsRepository get _repository =>
      ExperimentalSettingsRepository(ref.read(databaseProvider));

  @override
  Future<ExperimentalSettings> build() => _repository.load();

  Future<void> change(
    ExperimentalSettings Function(ExperimentalSettings) apply,
  ) async {
    final next = apply(state.value ?? ExperimentalSettings.defaults);
    state = AsyncData(next);
    await _repository.save(next);
  }
}

final experimentalSettingsProvider =
    AsyncNotifierProvider<ExperimentalSettingsController, ExperimentalSettings>(
      ExperimentalSettingsController.new,
    );
