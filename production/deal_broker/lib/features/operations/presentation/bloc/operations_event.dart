import '../../domain/shipment_execution.dart';
sealed class OperationsEvent{const OperationsEvent();}
final class OperationsLoad extends OperationsEvent{const OperationsLoad();}
final class OperationsCommand extends OperationsEvent{
 OperationsCommand(this.workspace,this.step,this.complete,List<ExecutionEvidence> evidence):evidence=List.unmodifiable(evidence);
 final ShipmentWorkspace workspace;final ExecutionStep step;final bool complete;final List<ExecutionEvidence> evidence;
}
