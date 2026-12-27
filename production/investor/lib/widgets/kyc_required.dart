import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/kyc_required_part.dart';
part 'widget_parts/investor_kyc_card.dart';

String? _unfinishedKyc(BuildContext context) {
  final access = context.watch<AccessBloc?>()?.state;
  return access is AccessReady && access.party.kycStatus != 'approved'
      ? access.party.kycStatus
      : null;
}

/// True when the server refused [error]'s request and unfinished KYC is why.
/// A wallet is only opened once KYC is approved, so its absence is expected.
bool refusedForKyc(BuildContext context, Object? error) {
  final unfinished = kycUnfinished(context);
  return unfinished &&
      error is ApiException &&
      (error.status == 403 ||
          (error.status == 409 && error.code == 'wallet_not_provisioned'));
}

bool kycUnfinished(BuildContext context) => _unfinishedKyc(context) != null;


