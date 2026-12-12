import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/wallet.dart';
import 'wallet_repository.dart';

String secureWithdrawalKey(){
 final rng=Random.secure();return 'dbr-withdrawal-'+List.generate(32,(_)=>rng.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
}
abstract interface class WithdrawalRecordStorage{
 Future<String?> read(String key);
 Future<void> write(String key,String value);
}
final class PlatformWithdrawalStorage implements WithdrawalRecordStorage{
 const PlatformWithdrawalStorage();
 static const storage=FlutterSecureStorage();
 @override Future<String?> read(String key)async{if(kIsWeb)throw UnsupportedError('Web durability unverified');return storage.read(key:key);}
 @override Future<void> write(String key,String value)async{if(kIsWeb)throw UnsupportedError('Web durability unverified');await storage.write(key:key,value:value);}
}
final class SecureWithdrawalIntentStore implements WithdrawalIntentStore{
 const SecureWithdrawalIntentStore(this.storage);
 final WithdrawalRecordStorage storage;
 static Future<void> _tail=Future.value();
 Future<T> serial<T>(Future<T> Function() run)async{
   final prior=_tail,done=Completer<void>();_tail=done.future;await prior;
   try{return await run();}finally{done.complete();}
 }
 String key(String a,String p)=>'shehnat.dbr.withdrawal.v1.${walletId(a)}.${walletId(p)}';
 WithdrawalIntent decode(Object? j)=>decodeWithdrawalIntent(Map<String,dynamic>.from(j as Map));
 Future<WalletJson> read(String a,String p)async{
   final raw=await storage.read(key(a,p));
   final j=raw==null?<String,dynamic>{'pending':null,'receipts':<dynamic>[]}:Map<String,dynamic>.from(jsonDecode(raw) as Map);
   void check(WithdrawalIntent i){if(i.actorId!=a||i.partyId!=p)throw StateError('Scope mismatch');}
   if(j['pending']!=null)check(decode(j['pending']));
   for(final row in (j['receipts'] as List).cast<Map>()){check(decode(row['intent']));WithdrawalReceipt.fromJson(Map<String,dynamic>.from(row['receipt'] as Map));}
   return j;
 }
 WithdrawalIntent? intent(WalletJson j)=>j['pending']==null?null:decode(j['pending']);
 Future<void> save(String a,String p,WalletJson j)async{
   final encoded=jsonEncode(j);await storage.write(key(a,p),encoded);
   if(await storage.read(key(a,p))!=encoded)throw StateError('Persistence unconfirmed');
 }
 @override Future<WithdrawalIntent?> pending(String a,String p)=>serial(()async=>intent(await read(a,p)));
 @override Future<List<SavedWithdrawal>> receipts(String a,String p)=>serial(()async{
   final j=await read(a,p);return List.unmodifiable((j['receipts'] as List).cast<Map>().map((r)=>SavedWithdrawal(decode(r['intent']),WithdrawalReceipt.fromJson(Map<String,dynamic>.from(r['receipt'] as Map)))));
 });
 @override Future<WithdrawalIntent> reserve(WithdrawalIntent i)=>serial(()async{
   final j=await read(i.actorId,i.partyId),old=intent(j);
   if(old!=null)return old;
   if((j['receipts'] as List).any((r)=>r['intent']['key']==i.key))throw StateError('Used key');
   j['pending']=encodeWithdrawalIntent(i);await save(i.actorId,i.partyId,j);return i;
 });
 @override Future<void> confirm(WithdrawalIntent i,WithdrawalReceipt r)=>serial(()async{
   final j=await read(i.actorId,i.partyId),old=intent(j);
   if(old==null||!sameWithdrawalIntent(old,i))throw StateError('Pending command mismatch');
   (j['receipts'] as List).add({'intent':encodeWithdrawalIntent(i),'receipt':{'id':r.id,'status':r.status,'version':r.version,'replayed':r.replayed}});
   j['pending']=null;await save(i.actorId,i.partyId,j);
 });
}
