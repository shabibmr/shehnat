import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';

final class InvestmentCalculatorState {
  const InvestmentCalculatorState({this.amount = ''});
  final String amount;
}

/// Local hypothetical input; never dispatches financial commands.
final class InvestmentCalculatorCubit extends Cubit<InvestmentCalculatorState> {
  InvestmentCalculatorCubit() : super(const InvestmentCalculatorState());

  void changeAmount(String amount) =>
      emit(InvestmentCalculatorState(amount: amount));

  InvestmentProjection? evaluate(ProjectionTerms terms) {
    try {
      return projectInvestment(terms, BigInt.parse(centsFromUsd(state.amount)));
    } on FormatException {
      return null;
    }
  }

  InvestmentCalculatorDraft? draftFor(ListingDetail detail, CurrentFundingAllocation funding) {
    try {
      return draftForAmount(detail, ProjectionTerms.fromApproved(detail, funding), state.amount);
    } on FormatException {
      return null;
    }
  }
}
