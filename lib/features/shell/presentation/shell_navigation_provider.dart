import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    state = state.copyWith(hisaabLocalIndex: index);
  }

  void setSplitIndex(int index) {
    state = state.copyWith(splitLocalIndex: index);
  }

  void setPartyIndex(int index) {
    state = state.copyWith(partyLocalIndex: index);
  }
}

final moduleNavProvider = StateNotifierProvider<ModuleNavNotifier, ModuleNavState>((ref) {
  return ModuleNavNotifier();
});
