import '../../domain/listing_plan.dart';
final class PlanningState{
 const PlanningState({this.detail,this.options,this.saved,this.uploaded,this.busy=false,this.reloadRequired=false,this.error});
 final PlanJson? detail,options;
 final SavedPlan? saved;
 final String? uploaded,error;
 final bool busy,reloadRequired;
}
