import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/planning_repository.dart';
import 'planning_event.dart';
import 'planning_state.dart';
final class PlanningBloc extends Bloc<PlanningEvent,PlanningState>{
 PlanningBloc(this.repo,this.id):super(const PlanningState()){
  on<PlanningEvent>(_handle);
 }
 final PlanningRepository repo;final String id;bool _busy=false;
 Future<void> _handle(PlanningEvent event,Emitter<PlanningState> emit)async{
  if(_busy||!repo.isCurrent||(state.reloadRequired&&event is! PlanningLoad))return;
  final old=state;_busy=true;emit(PlanningState(detail:old.detail,options:old.options,busy:true));
  try{
    final PlanningState next;
    switch(event){
      case PlanningLoad():next=PlanningState(detail:await repo.detail(id),options:await repo.options());
      case PlanningTemplatePage():next=PlanningState(detail:old.detail,options:await repo.options(templateOffset:event.offset));
      case PlanningSave():next=PlanningState(detail:old.detail,options:old.options,saved:await repo.save(id,event.plan));
      case PlanningUpload():await repo.requireWriter();next=PlanningState(detail:old.detail,options:old.options,uploaded:await repo.uploadEvidence(event.filename,event.bytes));
    }
    if(repo.isCurrent&&!emit.isDone)emit(next);
  }catch(_){if(repo.isCurrent&&!emit.isDone)emit(PlanningState(detail:old.detail,options:old.options,reloadRequired:event is PlanningSave,error:'action_failed'));}
  finally{_busy=false;}
 }
}
