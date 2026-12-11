import '../../domain/shipment_execution.dart';
final class OperationsState{
 const OperationsState({this.workspace,this.busy=false,this.requiresRefresh=false,this.canWrite=false});
 final ShipmentWorkspace? workspace;final bool busy,requiresRefresh,canWrite;
}
