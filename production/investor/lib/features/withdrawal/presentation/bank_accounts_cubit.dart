import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/json_read.dart';

import '../data/bank_account_data.dart';

class BankAccountsState {
  const BankAccountsState({
    this.accounts = const [],
    this.countries = const [],
    this.nextCursor,
    this.busy = true,
    this.loadFailed = false,
    this.message,
  });

  final List<OwnBankAccount> accounts;
  final List<({String id, String name})> countries;
  final String? nextCursor, message;
  final bool busy, loadFailed;
}

const _messages = {
  'invalid_iban': 'The IBAN is not valid. Check it against your statement.',
  'iban_country_mismatch': 'The IBAN country does not match the selected bank country.',
  'invalid_account_number': 'The account number is not valid.',
  'account_number_or_iban_required': 'Enter an IBAN or an account number.',
  'invalid_swift_code': 'The SWIFT/BIC code is not valid.',
  'bank_country_restricted': 'Accounts in this country cannot be accepted.',
  'fresh_bank_proof_required': 'Choose fresh supporting proof before submitting again.',
  'invalid_bank_proof': 'The proof document could not be used. Choose it again.',
  'bank_account_exists': 'This account is already on your list.',
  'withdrawal_open': 'This account has an open withdrawal and cannot be removed yet.',
  'stale_bank_account': 'This account changed. The list has been refreshed.',
};

class BankAccountsCubit extends Cubit<BankAccountsState> {
  BankAccountsCubit(this._api, {required this.isCurrent})
    : super(const BankAccountsState());

  final InvestorApi _api;
  final bool Function() isCurrent;

  void _check() {
    if (isClosed || !isCurrent()) throw StateError('Access changed');
  }

  (List<OwnBankAccount>, String?) _page(Map<String, dynamic> json) => (
    reqItems(json, OwnBankAccount.fromJson),
    optString(json, 'nextCursor'),
  );

  Future<void> load({String? message}) async {
    emit(const BankAccountsState());
    try {
      _check();
      final results = await Future.wait([_api.bankAccounts(), _api.countries()]);
      _check();
      final (accounts, next) = _page(results[0]);
      emit(BankAccountsState(
        accounts: accounts,
        nextCursor: next,
        countries: [
          for (final c in results[1]['items'] as List)
            (id: c['id'] as String, name: c['name'] as String),
        ],
        busy: false,
        message: message,
      ));
    } catch (_) {
      if (!isClosed) emit(const BankAccountsState(busy: false, loadFailed: true));
    }
  }

  BankAccountsState _with({required bool busy, String? message, List<OwnBankAccount>? accounts, String? nextCursor}) =>
      BankAccountsState(
        accounts: accounts ?? state.accounts,
        countries: state.countries,
        nextCursor: accounts == null ? state.nextCursor : nextCursor,
        busy: busy,
        message: message,
      );

  Future<void> more() async {
    final after = state.nextCursor;
    if (state.busy || after == null) return;
    emit(_with(busy: true));
    try {
      _check();
      final (accounts, next) = _page(await _api.bankAccounts(after: after));
      _check();
      emit(_with(busy: false, accounts: [...state.accounts, ...accounts], nextCursor: next));
    } catch (_) {
      if (!isClosed) emit(_with(busy: false, message: 'Unable to load more accounts. Try again.'));
    }
  }

  /// Uploads the proof, then submits the account. Submitting the same details
  /// again is safe: the server returns the account it already holds.
  Future<bool> add(NewBankAccount account) async {
    if (state.busy) return false;
    emit(_with(busy: true));
    try {
      _check();
      final upload = await _api.uploadDocument(account.proofUpload());
      _check();
      await _api.addBankAccount(account.body(reqString(upload, 'documentVersionId')));
      _check();
    } catch (error) {
      if (!isClosed) emit(_with(busy: false, message: _describe(error, 'The account was not confirmed. Check the list, then try again.')));
      return false;
    }
    await load(message: 'Account submitted. It can be used after verification.');
    return true;
  }

  /// An explicit preference only; this cannot submit a withdrawal.
  Future<void> setDefault(OwnBankAccount account) async {
    if (isClosed || !isCurrent() || state.busy || state.loadFailed ||
        account.status != 'verified' || account.isDefault != false ||
        !state.accounts.any((row) => row.id == account.id && row.version == account.version &&
          row.status == 'verified' && row.isDefault == false)) {
      return;
    }
    emit(_with(busy: true));
    try {
      _check();
      final receipt=await _api.setDefaultBankAccount(account.id,account.version);
      _check();
      if (reqString(receipt,'id')!=account.id ||
          reqInt(receipt,'version')!=account.version || !reqBool(receipt,'isDefault')) {
        throw const FormatException('Invalid default bank receipt');
      }
      reqBool(receipt,'replayed');
      await load(message:'Default bank preference updated.');
    } catch(error) {
      if (!isClosed && isCurrent()) {
        await load(message:_describe(error,'Default preference was not confirmed. Review the refreshed list.'));
      } else if (!isClosed) {
        emit(const BankAccountsState(busy:false,loadFailed:true));
      }
    }
  }

  Future<void> remove(OwnBankAccount account) async {
    if (state.busy) return;
    emit(_with(busy: true));
    try {
      _check();
      await _api.removeBankAccount(account.id, account.version);
      _check();
      await load(message: 'Account removed.');
    } catch (error) {
      if (!isClosed) await load(message: _describe(error, 'The removal was not confirmed. Check the list.'));
    }
  }

  String _describe(Object error, String fallback) =>
      error is ApiException ? _messages[error.code] ?? fallback : fallback;
}
