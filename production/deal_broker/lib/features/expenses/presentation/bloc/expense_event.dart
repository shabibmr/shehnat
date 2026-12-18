import '../../domain/expenses.dart';
sealed class ExpenseEvent{const ExpenseEvent();}
final class ExpenseLoad extends ExpenseEvent{const ExpenseLoad();}
final class ExpenseMoreHistory extends ExpenseEvent{const ExpenseMoreHistory();}
final class ExpenseMore extends ExpenseEvent{const ExpenseMore();}
final class ExpenseSubmit extends ExpenseEvent{const ExpenseSubmit(this.plan,this.draft);final ExpensePlan plan;final ExpenseDraft draft;}
final class ExpenseRetry extends ExpenseEvent{const ExpenseRetry(this.intent);final ExpenseIntent intent;}
