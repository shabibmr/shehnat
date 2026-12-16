import test from 'node:test';
import assert from 'node:assert/strict';
import {EventEmitter} from 'node:events';
import {makePool} from '../dist/db.js';

// An unhandled 'error' event ends the process, so both listeners must exist.
test('lost database connections do not crash the process',async()=>{
 const pool=makePool('postgresql://user@127.0.0.1:1/none');
 try{
  assert.doesNotThrow(()=>pool.emit('error',new Error('idle connection lost')));
  const checkedOut=new EventEmitter();
  pool.emit('connect',checkedOut);
  assert.doesNotThrow(()=>checkedOut.emit('error',new Error('connection lost in use')));
 }finally{await pool.end()}
});
