import { Loading } from './ui';
import '../styles/review.css';

// Text is the accessible status; the still blocks represent the pending rows.
export function ReviewLoading({label}:{label:string}){
  return <div className="review-loading">
    <Loading label={label}/>
    <div className="review-skeleton" aria-hidden="true"><span/><span/></div>
  </div>;
}
