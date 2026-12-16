import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/api/support_reference.dart';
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
    this.submissionUnconfirmed = false,
    this.message,
  });

  final List<OwnBankAccount> accounts;
  final List<({String id, String name})> countries;
  final String? nextCursor, message;
  final bool busy, loadFailed, submissionUnconfirmed;
}

const _messages = {
  'invalid_bank_names': 'Enter the bank and account holder names, up to 200 characters each.',
  'iban_country_mismatch': 'The IBAN country does not match the selected bank country.',
  'fresh_bank_proof_required': 'Choose fresh supporting proof before submitting again.',
  'invalid_iban': 'The IBAN is not valid. Check it against your statement.',
  'invalid_account_number': 'The account number is not valid.',
  'account_number_or_iban_required': 'Enter an IBAN or an account number.',
  'invalid_swift_code': 'The SWIFT/BIC code is not valid.',
  'bank_country_restricted': 'Accounts in this country cannot be accepted.',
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
  bool _working = false;
  bool get _allowed => !isClosed && isCurrent();

  void _check() {
    if (isClosed || !isCurrent()) throw StateError('Access changed');
  }

  (List<OwnBankAccount>, String?) _page(Map<String, dynamic> json) {
    final accounts = reqItems(json, OwnBankAccount.fromJson);
    final next = optString(json, 'nextCursor');
    if (accounts.length > 50 ||
        accounts.map((account) => account.id).toSet().length != accounts.length ||
        (next != null && (accounts.isEmpty || next != accounts.last.id))) {
      throw const FormatException('Invalid bank account page');
    }
    return (accounts, next);
  }

  Future<void> load({String? message}) async {
    if (_working || !_allowed) return;
    _working = true;
    try {
      await _reload(message: message);
    } finally {
      _working = false;
    }
  }

  Future<void> _reload({String? message}) async {
    if (!_allowed) return;
    final recovery = state.submissionUnconfirmed;
    emit(BankAccountsState(submissionUnconfirmed: recovery));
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
        message: message ?? (recovery ? 'Bank accounts refreshed. Review the list before submitting another account.' : null),
      ));
    } catch (_) {
      if (!isClosed) emit(BankAccountsState(busy: false, loadFailed: true, submissionUnconfirmed: recovery));
    }
  }

  BankAccountsState _with({required bool busy, String? message, List<OwnBankAccount>? accounts, String? nextCursor, bool? submissionUnconfirmed}) =>
      BankAccountsState(
        accounts: accounts ?? state.accounts,
        countries: state.countries,
        nextCursor: accounts == null ? state.nextCursor : nextCursor,
        busy: busy,
        submissionUnconfirmed: submissionUnconfirmed ?? state.submissionUnconfirmed,
        message: message,
      );

  Future<void> more() async {
    final after = state.nextCursor;
    if (_working || !_allowed || state.busy || after == null) return;
    _working = true;
    emit(_with(busy: true));
    try {
      _check();
      final (accounts, next) = _page(await _api.bankAccounts(after: after));
      _check();
      final seen = state.accounts.map((account) => account.id).toSet();
      if (next == after || accounts.any((account) => seen.contains(account.id))) {
        throw const FormatException('Non-advancing bank account page');
      }
      emit(_with(busy: false, accounts: [...state.accounts, ...accounts], nextCursor: next));
    } catch (error) {
      if (!isClosed) {
        if (!_allowed || error is FormatException ||
            (error is ApiException && (error.status == 401 || error.status == 403))) {
          emit(const BankAccountsState(busy: false, loadFailed: true));
        } else {
          emit(_with(busy: false, message: InvestorStrings().unableToLoadMoreAccounts));
        }
      }
    } finally {
      _working = false;
    }
  }

  /// Uploads proof before submitting. An ambiguous outcome is not a receipt;
  /// refresh the owned list before deciding whether another submission is needed.
  Future<bool> add(NewBankAccount account) async {
    if (_working || !_allowed || state.busy || state.loadFailed || state.submissionUnconfirmed) return false;
    _working = true;
    var dispatched = false;
    emit(_with(busy: true));
    try {
      _check();
      account.validateDetails();
      final upload = await _api.uploadDocument(account.proofUpload());
      _check();
      final proofVersion = reqString(upload, 'documentVersionId');
      if (proofVersion.isEmpty) throw const FormatException('Invalid proof receipt');
      dispatched = true;
      final receipt = await _api.addBankAccount(account.body(proofVersion));
      _check();
      if (reqString(receipt, 'id').isEmpty ||
          reqString(receipt, 'status') != 'pending' ||
          reqInt(receipt, 'version') < 1) {
        throw const FormatException('Invalid bank submission receipt');
      }
      reqBool(receipt, 'replayed');
      await _reload(message: InvestorStrings().accountSubmittedItCanBe);
      return true;
    } catch (error) {
      if (!isClosed) {
        if (!_allowed || (error is ApiException && (error.status == 401 || error.status == 403))) {
          emit(const BankAccountsState(busy: false, loadFailed: true));
        } else {
          // Only explicitly documented rejections establish a refused request.
          // A timeout or malformed receipt after dispatch is not a refusal.
          final refused = error is ApiException && error.status >= 400 && error.status < 500 &&
              const {'invalid_request', 'invalid_iban', 'invalid_account_number',
                'account_number_or_iban_required', 'invalid_swift_code', 'bank_country_restricted',
                'invalid_bank_proof', 'party_not_eligible', 'bank_account_exists', 'iban_country_mismatch', 'fresh_bank_proof_required'}.contains(error.code);
          final uncertain = dispatched && !refused;
          emit(_with(busy: false, submissionUnconfirmed: uncertain,
            message: uncertain ? 'The account was not confirmed. Refresh bank accounts and review the list before submitting again.'
                : _describe(error, 'The account was not confirmed. Check the list, then try again.')));
        }
      }
      return false;
    } finally {
      _working = false;
    }
  }

  /// An explicit preference only; this cannot submit a withdrawal.
  Future<void> setDefault(OwnBankAccount account) async {
    if (_working || !_allowed || state.busy || state.loadFailed || state.submissionUnconfirmed ||
        account.status != 'verified' || account.isDefault != false ||
        !state.accounts.any((row) => row.id == account.id && row.version == account.version &&
          row.status == 'verified' && row.isDefault == false)) {
      return;
    }
    _working = true;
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
      await _reload(message:InvestorStrings().defaultBankPreferenceUpdated);
    } catch(error) {
      if (!isClosed && isCurrent()) {
        await _reload(message:_describe(error,'Default preference was not confirmed. Review the refreshed list.'));
      } else if (!isClosed) {
        emit(const BankAccountsState(busy:false,loadFailed:true));
      }
    } finally {
      _working = false;
    }
  }

  Future<void> remove(OwnBankAccount account) async {
    if (_working || !_allowed || state.busy ||
        !state.accounts.any((row) => row.id == account.id && row.version == account.version)) {
      return;
    }
    _working = true;
    emit(_with(busy: true));
    try {
      _check();
      final receipt = await _api.removeBankAccount(account.id, account.version);
      _check();
      if (reqString(receipt, 'id') != account.id ||
          !reqBool(receipt, 'removed') ||
          reqInt(receipt, 'version') != account.version + 1) {
        throw const FormatException('Invalid bank removal receipt');
      }
      await _reload(message: InvestorStrings().accountRemoved);
    } catch (error) {
      if (_allowed) {
        await _reload(message: _describe(error, 'The removal was not confirmed. Check the list.'));
      } else if (!isClosed) {
        emit(const BankAccountsState(busy: false, loadFailed: true));
      }
    } finally {
      _working = false;
    }
  }

  String _describe(Object error, String fallback) =>
      (error is ApiException ? _messages[error.code] ?? fallback :
      error is BankDetailsException ? _messages[error.code] ?? fallback : fallback) +
      safeSupportReference(error);
}
