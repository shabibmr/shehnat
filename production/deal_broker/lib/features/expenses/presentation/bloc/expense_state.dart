import '../../domain/expenses.dart';
final class ExpenseState{
 const ExpenseState({this.plan,this.effectiveBudget,this.expenses,this.overruns,this.pending,this.receipts=const [],this.rows=const [],this.hasMore=false,this.busy=false,this.uncertain=false,this.canWrite=false,this.storageReady=false});
 final BigInt? effectiveBudget;
 final ExpensePlan? plan;final ExpenseSnapshot? expenses;final OverrunSummary? overruns;final ExpenseIntent? pending;
 final List<SavedExpenseReceipt> receipts;final List<OverrunRecord> rows;
 final bool hasMore,busy,uncertain,canWrite,storageReady;
}
