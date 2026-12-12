final class ServicesState<T>{
 const ServicesState({this.data,this.loading=false,this.failed=false});
 final T? data;final bool loading,failed;
}
