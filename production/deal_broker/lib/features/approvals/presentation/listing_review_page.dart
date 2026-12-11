import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../data/listing_review_repository.dart';
import '../domain/listing_review.dart';

class ListingReviewPage extends StatefulWidget {
  const ListingReviewPage({super.key,required this.repository,required this.listingId,required this.onEdit});
  final ListingReviewRepository repository;
  final String listingId;
  final VoidCallback onEdit;
  @override
  State<ListingReviewPage> createState()=>_ListingReviewPageState();
}
class _ListingReviewPageState extends State<ListingReviewPage>{
  late Future<ReviewSnapshot> _data;
  final _reason=TextEditingController();
  bool _busy=false,_uncertain=false;
  int _generation=0;
  @override
  void initState(){super.initState();_data=widget.repository.load(widget.listingId);}
  @override
  void didUpdateWidget(covariant ListingReviewPage oldWidget){
    super.didUpdateWidget(oldWidget);
    if(!identical(oldWidget.repository,widget.repository)||oldWidget.listingId!=widget.listingId){
      _generation++;_busy=false;_uncertain=false;_reason.clear();
      _data=widget.repository.load(widget.listingId);
    }
  }
  @override
  void dispose(){_generation++;_reason.dispose();super.dispose();}
  void _refresh(){
    if(_busy)return;
    setState((){_uncertain=false;_data=widget.repository.load(widget.listingId);});
  }
  Future<void> _command(Future<ReviewSnapshot> Function() run,{bool edit=false})async{
    if(_busy||_uncertain)return;
    final g=_generation;
    setState(()=>_busy=true);
    try{
      final fresh=await run();
      if(!mounted||g!=_generation)return;
      setState((){_data=Future.value(fresh);_reason.clear();});
      if(edit)widget.onEdit();
    }catch(_){
      if(mounted&&g==_generation)setState(()=>_uncertain=true);
    }finally{
      if(mounted&&g==_generation)setState(()=>_busy=false);
    }
  }
  Future<bool> _confirm(String title,String message)async=>
    await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(title),
      content:Text(message),actions:[
        ShehnatButton(label:'Cancel',variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
        ShehnatButton(label:'Confirm',onPressed:()=>Navigator.pop(c,true)),
      ]))==true;

  @override
  Widget build(BuildContext context)=>FutureBuilder<ReviewSnapshot>(
    key:ValueKey((widget.repository,widget.listingId)),future:_data,builder:(context,snapshot){
      if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      final s=snapshot.data;
      if(snapshot.hasError||s==null)return Center(child:ShehnatEmptyState(title:'Review unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:_refresh)));
      final l=s.lifecycle,enabled=!_busy&&!_uncertain;
      final plan=s.detail['plan'];
      final locked=const {'approved','live','completed'}.contains(l.status);
      final repo=widget.repository;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        ShehnatDocHeader(title:'Listing review',subtitle:'Revision ${l.revision} · ${l.status.replaceAll('_',' ')}'),
        const SizedBox(height:ShehnatSpace.space2),
        if(_uncertain)const ShehnatCallout(message:'Action outcome not confirmed. Refresh and inspect the server state before trying again.'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:_busy?null:_refresh),
        if(locked&&plan is Map&&plan['id']!=null&&plan['id']==(s.detail['listing'] as Map)['approved_version_id'])
          ShehnatPanel(title:'Approved terms (locked)',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Manager capital: ${plan['manager_capital_pct']}%'),
            Text('Investor profit share: ${plan['investor_profit_pct']}%'),
            Text('Minimum investment: USD ${reviewMoney(reviewCents(plan['minimum_investment_cents']))}'),
            if(l.deadline!=null)Text('Deposit deadline (UTC): ${l.deadline!.toIso8601String()}'),
          ])),
        for(final o in s.offers)
          Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space2),child:ShehnatPanel(
            title:'Revised terms · revision ${o.revision}',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(o.reason),
              Text('Manager capital: ${o.capital}%'),
              Text('Investor profit share: ${o.profit}%'),
              Text('Minimum investment: USD ${reviewMoney(o.minimum)}'),
              Text('Expiry (UTC): ${o.expires.toIso8601String()}'),
              if(o.decision!=null)Text('Response: ${o.decision}'),
              if(o.actionable(l,DateTime.now()))...[
                const ShehnatCallout(message:'Acceptance submits revised terms for fresh approval. It does not approve or fund the listing.'),
                Wrap(spacing:ShehnatSpace.space1,runSpacing:ShehnatSpace.space1,children:[
                  for(final accept in [true,false])ShehnatButton(label:accept?'Accept terms':'Decline terms',
                    variant:accept?ShehnatButtonVariant.primary:ShehnatButtonVariant.secondary,
                    onPressed:enabled?()async{
                      final g=_generation;
                      if(await _confirm(accept?'Accept revised terms?':'Decline revised terms?',o.reason)&&mounted&&g==_generation){
                        await _command(()=>repo.respond(s,o,accept:accept));
                      }
                    }:null),
                ]),
              ]else if(o.decision==null)const Text('Offer no longer actionable.'),
            ]),
          )),
        if(l.returned&&!s.hasPendingOffer(DateTime.now()))ShehnatButton(label:'Reopen for correction',
          onPressed:enabled?()=>_command(()=>repo.reopen(s),edit:true):null),
        if(l.status=='rejected')const ShehnatCallout(message:'Final rejection. Broker correction is not available.'),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Status history',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final item in l.items)Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space1),
            child:Text('${item.createdAt.toIso8601String()} · ${item.previous??'Created'} → ${item.next}')),
          if(l.hasMore)const Text('Showing latest 100 status changes.'),
          const ShehnatCallout(message:'Detailed reviewer comments are not supplied by this history endpoint.'),
        ])),
        if(l.mayWithdraw)...[
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatPanel(title:'Withdraw listing',child:Column(children:[
            ShehnatTextField(label:'Reason',controller:_reason,enabled:enabled),
            const SizedBox(height:ShehnatSpace.space1),
            ShehnatButton(label:'Withdraw',variant:ShehnatButtonVariant.danger,onPressed:enabled?()async{
              final reason=_reason.text.trim(),g=_generation;
              if(reason.isEmpty||reason.length>1000)return;
              if(await _confirm('Withdraw listing?','The server must confirm eligibility. This is not a refund or deletion.')&&mounted&&g==_generation){
                await _command(()=>repo.withdraw(s,reason));
              }
            }:null),
          ])),
        ],
      ]);
    });
}
