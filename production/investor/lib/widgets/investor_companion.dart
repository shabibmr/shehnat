import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/investor_companion_header.dart';
part 'widget_parts/shehnat_personal_header.dart';

/// A presentation-only classification. Never use this to authorize a route or
/// command. AccessBloc and the server remain authoritative.
enum CompanionStatus { checking, unavailable, verification, review, correction, restricted, ready }

class CompanionPresentation {
  const CompanionPresentation(this.status, {this.name});
  final CompanionStatus status;
  final String? name;

  factory CompanionPresentation.fromAccess(AccessState access,String? accountId) {
    if(accountId==null)return const CompanionPresentation(CompanionStatus.unavailable);
    if(access is AccessLoading)return const CompanionPresentation(CompanionStatus.checking);
    if(access is! AccessReady)return const CompanionPresentation(CompanionStatus.unavailable);
    if(access.account.id!=accountId||access.account.accountType!='customer'||access.account.partyId!=access.party.id){
      return const CompanionPresentation(CompanionStatus.unavailable);
    }
    final party=access.party;
    final names=[party.firstName?.trim(),party.displayName.trim()];
    final name=names.whereType<String>().where((value)=>value.isNotEmpty).firstOrNull;
    var result=CompanionStatus.restricted;
    if(party.status=='active'){
      final kyc=party.kycStatus;
      if(const ['draft','not_submitted','expired'].contains(kyc)){
        result=CompanionStatus.verification;
      }else if(const ['pending','submitted','under_review'].contains(kyc)){
        result=CompanionStatus.review;
      }else if(kyc=='returned'){
        result=CompanionStatus.correction;
      }else if(kyc=='approved'){
        result=access.canOpenWalletCommands?CompanionStatus.ready:CompanionStatus.restricted;
      }else if(!const ['rejected','withdrawn'].contains(kyc)){
        result=CompanionStatus.unavailable;
      }
    }
    return CompanionPresentation(result,name:name);
  }

  bool get showVerification => switch (status) {
    CompanionStatus.verification || CompanionStatus.review ||
    CompanionStatus.correction || CompanionStatus.restricted => true,
    _ => false,
  };

  String message(InvestorStrings copy) => switch (status) {
    CompanionStatus.checking => copy.companionChecking,
    CompanionStatus.unavailable => copy.companionUnavailable,
    CompanionStatus.verification => copy.companionVerification,
    CompanionStatus.review => copy.companionReview,
    CompanionStatus.correction => copy.companionCorrection,
    CompanionStatus.restricted => copy.companionRestricted,
    CompanionStatus.ready => copy.companionOverview,
  };
}


