import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/funding.dart';
import 'funding_repository.dart';

String secureDepositKey(){
  final rng=Random.secure();
  return 'dbr-deposit-${List.generate(32,(_)=>rng.nextInt(256).toRadixString(16).padLeft(2,'0')).join()}';
}
abstract interface class DepositRecordStorage{
 Future<String?> read(String key);
 Future<void> write(String key,String value);
}
final class PlatformDepositStorage implements DepositRecordStorage{
 const PlatformDepositStorage();
 static const _storage=FlutterSecureStorage();
 @override Future<String?> read(String key)async{
   if(kIsWeb)throw UnsupportedError('Durable web payment storage not verified');
   return _storage.read(key:key);
 }
 @override Future<void> write(String key,String value)async{
   if(kIsWeb)throw UnsupportedError('Durable web payment storage not verified');
   await _storage.write(key:key,value:value);
 }
}
/// A single encrypted record holds pending intent OR confirmed intent+receipt.
/// Serializes callers within one Dart isolate, not across processes/devices.
/// Backend idempotency and one-deposit constraint remain mandatory.
final class SecureDepositIntentStore implements DepositIntentStore{
 const SecureDepositIntentStore(this.storage);
 final DepositRecordStorage storage;
 static Future<void> _tail=Future.value();
 Future<T> _serial<T>(Future<T> Function() run)async{
   final previous=_tail,done=Completer<void>();
   _tail=done.future;
   await previous;
   try{return await run();}finally{done.complete();}
 }
 String _key(String actor,String listing)=>'shehnat.dbr.deposit.v1.${fundingId(actor)}.${fundingId(listing)}';
 Future<FundingJson?> _read(String actor,String listing)async{
   final raw=await storage.read(_key(actor,listing));
   if(raw==null)return null;
   final r=Map<String,dynamic>.from(jsonDecode(raw) as Map),i=decodeDeposit(Map<String,dynamic>.from(r['intent'] as Map));
   if(i.actorId!=actor||i.listingId!=listing||!const {'pending','confirmed'}.contains(r['status']))throw StateError('Invalid deposit record');
   if(r['status']=='confirmed')DepositReceipt.fromJson(Map<String,dynamic>.from(r['receipt'] as Map));
   return r;
 }
 DepositIntent _intent(FundingJson r)=>decodeDeposit(Map<String,dynamic>.from(r['intent'] as Map));
 @override Future<DepositIntent?> pending(String actorId,String listingId)=>_serial(()async{
   final r=await _read(actorId,listingId);return r?['status']=='pending'?_intent(r!):null;
 });
 @override Future<ConfirmedDeposit?> confirmed(String actorId,String listingId)=>_serial(()async{
   final r=await _read(actorId,listingId);
   return r?['status']=='confirmed'?ConfirmedDeposit(_intent(r!),DepositReceipt.fromJson(Map<String,dynamic>.from(r['receipt'] as Map))):null;
 });
 @override Future<DepositIntent> reserve(DepositIntent intent)=>_serial(()async{
   final r=await _read(intent.actorId,intent.listingId);
   if(r!=null){
     if(r['status']=='confirmed')throw StateError('Deposit already confirmed');
     return _intent(r);
   }
   await storage.write(_key(intent.actorId,intent.listingId),jsonEncode({'status':'pending','intent':encodeDeposit(intent)}));
   final verified=await _read(intent.actorId,intent.listingId);
   if(verified==null||verified['status']!='pending'||!sameDepositIntent(_intent(verified),intent))throw StateError('Reservation not confirmed');
   return intent;
 });
 @override Future<void> confirm(DepositIntent intent,DepositReceipt receipt)=>_serial(()async{
   final r=await _read(intent.actorId,intent.listingId);
   if(r==null||!sameDepositIntent(_intent(r),intent))throw StateError('Intent changed');
   if(r['status']=='confirmed'){
     final old=DepositReceipt.fromJson(Map<String,dynamic>.from(r['receipt'] as Map));
     if(old.contributionId!=receipt.contributionId||old.journalId!=receipt.journalId)throw StateError('Receipt conflict');
     return;
   }
   await storage.write(_key(intent.actorId,intent.listingId),jsonEncode({'status':'confirmed','intent':encodeDeposit(intent),
     'receipt':{'contributionId':receipt.contributionId,'journalId':receipt.journalId,'replayed':receipt.replayed}}));
   final verified=await _read(intent.actorId,intent.listingId);
   if(verified==null||verified['status']!='confirmed'||!sameDepositIntent(_intent(verified),intent)){
     throw StateError('Receipt persistence not confirmed');
   }
   final saved=DepositReceipt.fromJson(Map<String,dynamic>.from(verified['receipt'] as Map));
   if(saved.contributionId!=receipt.contributionId||saved.journalId!=receipt.journalId||saved.replayed!=receipt.replayed){
     throw StateError('Receipt persistence mismatch');
   }
 });
}
