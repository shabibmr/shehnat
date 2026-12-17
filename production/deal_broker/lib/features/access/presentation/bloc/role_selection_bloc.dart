import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/account_session.dart';
import 'role_selection_event.dart';
import 'role_selection_state.dart';

/// Deal Broker role choice (DBR-010). The choice only routes the current
/// identity generation into onboarding; the backend grants the role after KYC
/// and independent manager_registration approval.
final class RoleSelectionBloc extends Bloc<RoleSelectionEvent, RoleSelectionState> {
  RoleSelectionBloc(AccountSessionActions actions)
      : _select = SelectDealBrokerRole(actions), super(const RoleSelectionState()) {
    on<RoleSelectionDealBrokerChosen>((event, emit) async {
      if (state.submitting) return;
      emit(const RoleSelectionState(submitting: true));
      try {
        await _select();
        if (!emit.isDone) emit(const RoleSelectionState());
      } catch (_) {
        if (!emit.isDone) emit(const RoleSelectionState(failed: true));
      }
    });
  }
  final SelectDealBrokerRole _select;
}
