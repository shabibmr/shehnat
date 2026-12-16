import 'package:shehnat_investor/l10n/experience_copy.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Nonsensitive, device-local display settings only. No account IDs, secrets,
/// real financial details or demo engine state are persisted here.
class LocalAppearancePreferences {
  const LocalAppearancePreferences({this.mint = false, this.reduceMotion = false});
  final bool mint, reduceMotion;
}

class PreferencesCubit extends Cubit<LocalAppearancePreferences> {
  PreferencesCubit({SharedPreferences? prefs})
      : _prefs = prefs,
        super(LocalAppearancePreferences(
          mint: prefs?.getBool(_mintKey) ?? false,
          reduceMotion: prefs?.getBool(_motionKey) ?? false,
        ));
  static const _mintKey = 'investor.appearance.mint';
  static const _motionKey = 'investor.appearance.reduceMotion';
  final SharedPreferences? _prefs;
  Future<void> _pending = Future.value();

  void setMint(bool mint) {
    if (isClosed || mint == state.mint) return;
    emit(LocalAppearancePreferences(mint: mint, reduceMotion: state.reduceMotion));
    _persist(_mintKey, mint);
  }

  void setReduceMotion(bool reduceMotion) {
    if (isClosed || reduceMotion == state.reduceMotion) return;
    emit(LocalAppearancePreferences(mint: state.mint, reduceMotion: reduceMotion));
    _persist(_motionKey, reduceMotion);
  }

  void _persist(String key, bool value) {
    final prefs = _prefs;
    if (prefs == null) return;
    // Serialize rapid changes; failures do not mutate any account state.
    _pending = _pending.then((_) async {
      try { await prefs.setBool(key, value); } catch (_) {}
    });
  }

  @override
  Future<void> close() async {
    await super.close();
    await _pending;
  }
}

class LocalAppearancePanel extends StatelessWidget {
  const LocalAppearancePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<PreferencesCubit?>();
    if (cubit == null) return const SizedBox.shrink();
    final preference = cubit.state;
    return ShehnatPanel(
      title: ExperienceCopy.appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: const Key('local-mint-appearance'),
            title: const Text(ExperienceCopy.mintAppearance),
            subtitle: Text(preference.mint ? ExperienceCopy.mint : ExperienceCopy.light),
            value: preference.mint,
            onChanged: cubit.setMint,
          ),
          SwitchListTile(
            key: const Key('local-reduce-motion'),
            title: const Text(ExperienceCopy.reduceMotion),
            value: preference.reduceMotion,
            onChanged: cubit.setReduceMotion,
          ),
          const ListTile(title: Text(ExperienceCopy.language), subtitle: Text(ExperienceCopy.english)),
          const Text(ExperienceCopy.appearanceScope),
        ],
      ),
    );
  }
}
