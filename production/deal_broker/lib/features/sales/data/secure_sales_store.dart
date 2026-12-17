import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/sales.dart';
import 'sales_repository.dart';
String secureSalesKey(){
 final rng=Random.secure();return 'dbr-sales-${List.generate(32,(_)=>rng.nextInt(256).toRadixString(16).padLeft(2,'0')).join()}';
}
abstract interface class SalesRecordStorage{
 Future<String?> read(String key);
 Future<void> write(String key,String value);
}
final class PlatformSalesStorage implements SalesRecordStorage{
 const PlatformSalesStorage();
 static const storage=FlutterSecureStorage();
 @override Future<String?> read(String key)async{if(kIsWeb)throw UnsupportedError('Web durability unverified');return storage.read(key:key);}
 @override Future<void> write(String key,String value)async{if(kIsWeb)throw UnsupportedError('Web durability unverified');await storage.write(key:key,value:value);}
}
final class SecureSalesIntentStore implements SalesIntentStore{
 const SecureSalesIntentStore(this.storage);
 final SalesRecordStorage storage;
 static Future<void> _tail=Future.value();
 Future<T> serial<T>(Future<T> Function() run)async{
   final prior=_tail,done=Completer<void>();_tail=done.future;await prior;
   try{return await run();}finally{done.complete();}
 }
 String key(String a,String s)=>'shehnat.dbr.sales.v1.${salesId(a)}.${salesId(s)}';
 SalesIntent decode(Object? r)=>decodeSalesIntent(Map<String,dynamic>.from(r as Map));
 Future<SalesJson> read(String a,String s)async{
   final raw=await storage.read(key(a,s));
   final j=raw==null?<String,dynamic>{'pending':null,'submissions':<dynamic>[]}:Map<String,dynamic>.from(jsonDecode(raw) as Map);
   void check(SalesIntent i){if(i.actorId!=a||i.scopeId!=s)throw StateError('Scope mismatch');}
   if(j['pending']!=null)check(decode(j['pending']));
   for(final row in (j['submissions'] as List).cast<Map>()){check(decode(row['intent']));salesId(row['resultId']);}
   return j;
 }
 SalesIntent? intent(SalesJson j)=>j['pending']==null?null:decode(j['pending']);
 Future<void> save(String a,String s,SalesJson j)async{
   final encoded=jsonEncode(j);await storage.write(key(a,s),encoded);
   if(await storage.read(key(a,s))!=encoded)throw StateError('Persistence unconfirmed');
 }
 @override Future<SalesIntent?> pending(String a,String s)=>serial(()async=>intent(await read(a,s)));
 @override Future<List<SalesSubmission>> submissions(String a,String s)=>serial(()async{
   final j=await read(a,s);return List.unmodifiable((j['submissions'] as List).cast<Map>().map((r)=>SalesSubmission(decode(r['intent']),salesId(r['resultId']))));
 });
 @override Future<SalesIntent> reserve(SalesIntent i)=>serial(()async{
   final j=await read(i.actorId,i.scopeId),old=intent(j);
   if(old!=null)return old;
   if((j['submissions'] as List).any((r)=>r['intent']['key']==i.key))throw StateError('Used key');
   j['pending']=encodeSalesIntent(i);await save(i.actorId,i.scopeId,j);return i;
 });
 @override Future<void> confirm(SalesIntent i,String resultId)=>serial(()async{
   salesId(resultId);final j=await read(i.actorId,i.scopeId),old=intent(j);
   if(old==null||!sameSalesIntent(old,i))throw StateError('Pending command mismatch');
   (j['submissions'] as List).add({'intent':encodeSalesIntent(i),'resultId':resultId});j['pending']=null;await save(i.actorId,i.scopeId,j);
 });
}
