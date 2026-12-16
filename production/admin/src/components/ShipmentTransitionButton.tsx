import {allowedAction,type Execution,type TransitionIntent} from '../api/operations';

export function ShipmentTransitionButton({execution,actorId,canOperate,busy,stepId,onReview}:{
 execution:Execution;actorId:string;canOperate:boolean;busy:boolean;stepId?:string;onReview:(intent:TransitionIntent)=>void;
}){
 const action=canOperate?allowedAction(execution,actorId,stepId):null;
 if(!action)return null;
 return <button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>onReview({
  action,version:execution.version,planRevision:execution.planRevision,...(stepId?{stepId}:{})
 })}>Review {action==='activate'?'activation':action}</button>;
}
