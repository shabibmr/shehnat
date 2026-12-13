import {ApiError} from '../api/client';

export type ReviewCommandRunner = <T>(command:()=>Promise<T>)=>Promise<T>;

// Page-local mutual exclusion, not a substitute for server versions, role
// checks or cross-tab protection. Never queue a stale competing command.
export function createReviewCommandLock(onBusy:(busy:boolean)=>void):{run:ReviewCommandRunner}{
  let busy=false;
  return {async run<T>(command:()=>Promise<T>):Promise<T>{
    if(busy)throw new ApiError(409,'review_command_busy');
    busy=true;
    try{
      onBusy(true);
      return await command();
    }finally{
      busy=false;
      onBusy(false);
    }
  }};
}
