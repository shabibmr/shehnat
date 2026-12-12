import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/services_repository.dart';
import 'services_event.dart';
import 'services_state.dart';
final class ServicesBloc<T> extends Bloc<ServicesEvent,ServicesState<T>>{
 ServicesBloc(this.repo,this.load):super(ServicesState<T>()){on<ServicesRefresh>(_refresh);}
 final BrokerServicesRepository repo;final Future<T> Function() load;bool busy=false;
 Future<void> _refresh(ServicesRefresh event,Emitter<ServicesState<T>> emit)async{
   if(busy||!repo.isCurrent)return;busy=true;emit(ServicesState<T>(loading:true));
   try{final data=await load();if(repo.isCurrent&&!emit.isDone)emit(ServicesState<T>(data:data));}
   catch(_){if(repo.isCurrent&&!emit.isDone)emit(ServicesState<T>(failed:true));}
   finally{busy=false;}
 }
}
