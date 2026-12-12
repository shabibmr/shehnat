import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/access/domain/access_repository.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/access_state.dart';

class FailingAccess implements AccessRepository {
  @override Future<BrokerAccess> currentAccess() async => throw StateError('synthetic failure');
}
void main(){
 test('access error returns to locked state',()async{
   final b=AccessBloc(FailingAccess());
   final states=<AccessState>[];
   final sub=b.stream.listen(states.add);
   b.add(const AccessRequested());
   await b.stream.firstWhere((s)=>s is AccessLocked);
   expect(states.any((s)=>s is AccessLoading),isTrue);
   expect(b.state,isA<AccessLocked>());
   await sub.cancel();await b.close();
 });
 test('expired lease before request never sends',()async{
   final lease=SessionLease(()async=>'synthetic');lease.revoke();
   var sends=0;
   final api=BrokerApiClient('https://example.test',lease,MockClient((_)async{ sends++;return http.Response('{}',200); }));
   addTearDown(api.invalidate);
   await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>()));expect(sends,0);
 });
 test('invalidated transport cannot reveal pending response',()async{
   final pending=Completer<http.Response>(),started=Completer<void>();
   final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_){started.complete();return pending.future;}));
   final future=api.get('/api/v1/me'),expected=expectLater(future,throwsA(isA<ApiFailure>()));
   await started.future;api.invalidate();pending.complete(http.Response('{"private":"synthetic"}',200));await expected;
 });
 test('each non-success response is rejected without leaking body',()async{
   for(final status in [403,404,409,422,429,500,503]){
     final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_)async=>http.Response('{"secret":"synthetic"}',status)));
     try{await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>().having((e)=>e.status,'status',status)));}
     finally{api.invalidate();}
   }
 });
}
