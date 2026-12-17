import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/expenses.dart';
import 'expense_repository.dart';
String secureExpenseKey(){
 final rng=Random.secure();return 'dbr-expense-${List.generate(32,(_)=>rng.nextInt(256).toRadixString(16).padLeft(2,'0')).join()}';
}
abstract interface class ExpenseRecordStorage{
 Future<String?> read(String key);
 Future<void> write(String key,String value);
}
final class PlatformExpenseStorage implements ExpenseRecordStorage{
 const PlatformExpenseStorage();
 static const storage=FlutterSecureStorage();
 @override Future<String?> read(String key)async{if(kIsWeb)throw UnsupportedError('Web durability unverified');return storage.read(key:key);}
 @override Future<void> write(String key,String value)async{if(kIsWeb)throw UnsupportedError('Web durability unverified');await storage.write(key:key,value:value);}
}
final class SecureExpenseIntentStore implements ExpenseIntentStore{
 const SecureExpenseIntentStore(this.storage);
 final ExpenseRecordStorage storage;
 static Future<void> _tail=Future.value();
 Future<T> serial<T>(Future<T> Function() run)async{
   final prior=_tail,done=Completer<void>();_tail=done.future;await prior;
   try{return await run();}finally{done.complete();}
 }
 String key(String a,String s)=>'shehnat.dbr.expense.v1.${expenseId(a)}.${expenseId(s)}';
 Future<ExpenseJson> read(String a,String s)async{
   final raw=await storage.read(key(a,s));
   final j=raw==null?<String,dynamic>{'pending':null,'receipts':<dynamic>[]}:Map<String,dynamic>.from(jsonDecode(raw) as Map);
   if(j['pending']!=null)validate(decodeExpenseIntent(Map<String,dynamic>.from(j['pending'] as Map)),a,s);
   for(final row in (j['receipts'] as List).cast<Map>()){
     validate(decodeExpenseIntent(Map<String,dynamic>.from(row['intent'] as Map)),a,s);
     ExpenseReceipt.fromJson(Map<String,dynamic>.from(row['receipt'] as Map));
   }
   return j;
 }
 void validate(ExpenseIntent i,String a,String s){if(i.actorId!=a||i.shipmentId!=s)throw StateError('Record scope mismatch');}
 ExpenseIntent? intent(ExpenseJson j)=>j['pending']==null?null:decodeExpenseIntent(Map<String,dynamic>.from(j['pending'] as Map));
 Future<void> save(String a,String s,ExpenseJson j)async{
   final encoded=jsonEncode(j);await storage.write(key(a,s),encoded);
   if(await storage.read(key(a,s))!=encoded)throw StateError('Durability unconfirmed');
 }
 @override Future<ExpenseIntent?> pending(String a,String s)=>serial(()async=>intent(await read(a,s)));
 @override Future<List<SavedExpenseReceipt>> receipts(String a,String s)=>serial(()async{
   final j=await read(a,s);
   return List.unmodifiable((j['receipts'] as List).cast<Map>().map((r)=>SavedExpenseReceipt(
     decodeExpenseIntent(Map<String,dynamic>.from(r['intent'] as Map)),ExpenseReceipt.fromJson(Map<String,dynamic>.from(r['receipt'] as Map)))));
 });
 @override Future<ExpenseIntent> reserve(ExpenseIntent i)=>serial(()async{
   final j=await read(i.actorId,i.shipmentId),old=intent(j);
   if(old!=null)return old;
   if((j['receipts'] as List).any((r)=>r['intent']['key']==i.key))throw StateError('Key already used');
   j['pending']=encodeExpenseIntent(i);await save(i.actorId,i.shipmentId,j);return i;
 });
 @override Future<void> confirm(ExpenseIntent i,ExpenseReceipt r)=>serial(()async{
   final j=await read(i.actorId,i.shipmentId),old=intent(j);
   if(old==null||!sameExpenseIntent(old,i))throw StateError('Pending command mismatch');
   (j['receipts'] as List).add({'intent':encodeExpenseIntent(i),'receipt':{'id':r.id,'status':r.status,'version':r.version,'replayed':r.replayed}});
   j['pending']=null;await save(i.actorId,i.shipmentId,j);
 });
}
