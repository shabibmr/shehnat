import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../domain/session_repository.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.status,this.code);
  final int status;
  final String code;
}

class BrokerApiClient {
  BrokerApiClient(String origin,this.session,this.transport,{this.onUnauthorized})
      :origin=AppConfig.parseOrigin(origin);
  final Uri origin;
  final SessionRepository session;
  final http.Client transport;
  final void Function()? onUnauthorized;
  bool _closed=false;
  void invalidate(){
    if(_closed)return;
    _closed=true;
    transport.close();
  }
  void _check(){
    if(_closed||!session.isCurrent)throw const ApiFailure(401,'session_changed');
  }
  Future<Map<String,dynamic>> get(String path)=>_request('GET',path);
  Future<Map<String,dynamic>> post(String path,Map<String,dynamic> body,{String? idempotencyKey})=>
    _request('POST',path,body:body,idempotencyKey:idempotencyKey);
  Future<Map<String,dynamic>> put(String path,Map<String,dynamic> body)=>_request('PUT',path,body:body);
  Future<Map<String,dynamic>> patch(String path,Map<String,dynamic> body)=>_request('PATCH',path,body:body);
  Future<http.StreamedResponse> _send(String method,String path,{Map<String,dynamic>? body,String? idempotencyKey,String accept='application/json'})async{
    _check();
    final rawPath=path.split('?').first;
    final relative=Uri.parse(path);
    final resolved=origin.resolveUri(relative);
    if(!rawPath.startsWith('/api/v1/')||relative.hasAuthority||relative.hasScheme||relative.hasFragment||
      resolved.origin!=origin.origin||
      !RegExp(r'^/api/v1/[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*$').hasMatch(rawPath)||
      rawPath=='/api/v1/staff'||rawPath.startsWith('/api/v1/staff/')){
      throw const FormatException('Invalid API path');
    }
    if(idempotencyKey!=null&&!RegExp(r'^[A-Za-z0-9_.:-]{1,100}$').hasMatch(idempotencyKey)){
      throw const FormatException('Invalid idempotency key');
    }
    final String token;
    try{token=await session.credential().timeout(const Duration(seconds:20));}
    catch(_){_deny();throw const ApiFailure(401,'credential_unavailable');}
    _check();
    if(token.trim().isEmpty){_deny();throw const ApiFailure(401,'missing_credential');}
    final request=http.Request(method,resolved)..followRedirects=false
      ..headers.addAll({'Accept':accept,'Authorization':'Bearer $token'});
    if(body!=null){request.headers['Content-Type']='application/json';request.body=jsonEncode(body);}
    if(idempotencyKey!=null)request.headers['Idempotency-Key']=idempotencyKey;
    final streamed=await transport.send(request).timeout(const Duration(seconds:20));
    _check();
    return streamed;
  }
  Future<Map<String,dynamic>> _request(String method,String path,{Map<String,dynamic>? body,String? idempotencyKey})async{
    final streamed=await _send(method,path,body:body,idempotencyKey:idempotencyKey);
    final response=await http.Response.fromStream(streamed).timeout(const Duration(seconds:20));
    _check();
    if(response.statusCode<200||response.statusCode>=300){
      var code='request_failed';
      try{
        final error=jsonDecode(response.body);
        if(error is Map&&error['code'] is String&&RegExp(r'^[a-z0-9_]{1,100}$').hasMatch(error['code'] as String))code=error['code'] as String;
      }on FormatException{/* No raw response exposure. */}
      if(response.statusCode==401)_deny();
      throw ApiFailure(response.statusCode,code);
    }
    final Object? value;
    try{value=jsonDecode(response.body);}on FormatException{throw ApiFailure(response.statusCode,'invalid_response');}
    if(value is! Map<String,dynamic>)throw ApiFailure(response.statusCode,'invalid_response');
    return value;
  }
  /// Only the accepted scoped sale evidence GET may return binary data.
  Future<Uint8List> readSaleEvidence(String shipment,String version)async{
    final id=RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}
    if(_closed)return;
    invalidate();
    onUnauthorized?.call();
  }
}
);
    if(!id.hasMatch(shipment)||!id.hasMatch(version))throw const FormatException('Invalid evidence identity');
    final response=await _send('GET','/api/v1/shipments/$shipment/sale-evidence/$version',accept:'application/pdf, image/jpeg, image/png');
    const max=5242880;
    final mime=response.headers['content-type']?.split(';').first.trim().toLowerCase();
    final signature=switch(mime){
      'application/pdf'=>[37,80,68,70,45],
      'image/jpeg'=>[255,216,255],
      'image/png'=>[137,80,78,71,13,10,26,10],
      _=><int>[],
    };
    if(response.statusCode!=200||signature.isEmpty||(response.contentLength??0)>max){
      await response.stream.listen((_){}).cancel();
      if(response.statusCode==401)_deny();
      throw ApiFailure(response.statusCode,'evidence_unavailable');
    }
    final bytes=BytesBuilder(copy:true);
    await for(final chunk in response.stream.timeout(const Duration(seconds:20))){
      _check();
      if(bytes.length+chunk.length>max)throw const ApiFailure(200,'invalid_evidence');
      bytes.add(chunk);
    }
    _check();
    final data=bytes.takeBytes();
    if(data.length<signature.length||(response.contentLength!=null&&response.contentLength!=data.length)||
      !List.generate(signature.length,(i)=>data[i]==signature[i]).every((v)=>v)){
      throw const ApiFailure(200,'invalid_evidence');
    }
    return data;
  }
  void _deny(){
    if(_closed)return;
    invalidate();
    onUnauthorized?.call();
  }
}
