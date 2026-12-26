import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_logger.dart';

/// Holds the active sub-tab index for Hisaab, Split, and Party modules.
/// Holds the selected sub-tab index for Hisaab, Split, and Party modules.
class ModuleNavState {
  final int hisaabLocalIndex;
  final int splitLocalIndex;
  final int partyLocalIndex;

  const ModuleNavState({
    this.hisaabLocalIndex = 0,
    this.splitLocalIndex = 0,
    this.partyLocalIndex = 0,
  });

  ModuleNavState copyWith({
    int? hisaabLocalIndex,
    int? splitLocalIndex,
    int? partyLocalIndex,
  }) {
    return ModuleNavState(
      hisaabLocalIndex: hisaabLocalIndex ?? this.hisaabLocalIndex,
      splitLocalIndex: splitLocalIndex ?? this.splitLocalIndex,
      partyLocalIndex: partyLocalIndex ?? this.partyLocalIndex,
    );
  }
}

class ModuleNavNotifier extends StateNotifier<ModuleNavState> {
  ModuleNavNotifier() : super(const ModuleNavState());

  void setHisaabIndex(int index) {
    AppLogger.instance.log('TAB', 'Hisaab tab switched', details: {'index': index});
    state = state.copyWith(hisaabLocalIndex: index);
  }

  void setSplitIndex(int index) {
    AppLogger.instance.log('TAB', 'Split tab switched', details: {'index': index});
    state = state.copyWith(splitLocalIndex: index);
  }

  void setPartyIndex(int index) {
    AppLogger.instance.log('TAB', 'Party tab switched', details: {'index': index});
    state = state.copyWith(partyLocalIndex: index);
  }
}

final moduleNavProvider = StateNotifierProvider<ModuleNavNotifier, ModuleNavState>((ref) {
  return ModuleNavNotifier();
});
