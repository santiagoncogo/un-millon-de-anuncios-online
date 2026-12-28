part of 'main.dart';

const _rxLabels = {
  'love':'❤️ Amor', 'up':'👍 Me gusta', 'like':'👏 Excelente',
  'down':'👎 No me gusta', 'dislike':'😮 Sorprendido',
};

/// Accept only full counters from this public listing. Reject stale or malformed receipts.
Obj checkedListingInteraction(Obj reply,String id,{String action='read',String? selected}){
  final counts=obj(reply['counts']);
  final status=txt(reply['status']);
  final active=reply['active'];
  if(!FavoriteLedger.validId(id)||txt(reply['listing_id'])!=id||
      active is! String||(active.isNotEmpty&&!_rxLabels.containsKey(active))||
      _rxLabels.keys.any((k)=>counts[k] is! int||(counts[k] as int)<0)){
    throw const FormatException('Respuesta de interacción incompleta');
  }
  if(action=='react'){
    if(!{'saved','unchanged'}.contains(status)||active!=selected||!_rxLabels.containsKey(selected))throw const FormatException('Reacción no confirmada');
  }else{
    if(action=='read'?status!='read':(!{'comment','review'}.contains(action)||!{'pending','published'}.contains(status))){
      throw const FormatException('Acción no confirmada');
    }
    if(reply['comments'] is! List||reply['reviews'] is! List)throw const FormatException('Datos incompletos');
    for(final key in ['comments','reviews']){
      if((reply[key] as List).any((it)=>txt(obj(it)['listing_id'])!=id))throw const FormatException('Anuncio incorrecto');
    }
  }
  return reply;
}

class ListingReactions extends StatefulWidget {
  final UmaStore s;
  final String listingId;
  final int refresh;
  const ListingReactions({super.key,required this.s,required this.listingId,required this.refresh});
  @override State<ListingReactions> createState()=>_ListingReactionsState();
}

class _ListingReactionsState extends State<ListingReactions>{
  Obj? data;
  String owner='',message='',pending='';
  int seq=0,reviewPage=1,commentPage=1,stars=5;
  bool again=false;
  final review=TextEditingController(),comment=TextEditingController();
  String get who=>widget.s.account.connected?'user.'+txt(widget.s.account.profile['id']):'guest';
  @override void initState(){super.initState();owner=who;unawaited(run());}
  @override void dispose(){seq++;review.dispose();comment.dispose();super.dispose();}
  @override void didUpdateWidget(ListingReactions old){
    super.didUpdateWidget(old);
    if(old.listingId!=widget.listingId||owner!=who){
      seq++;owner=who;data=null;pending='';message='';again=false;
      reviewPage=commentPage=1;stars=5;review.clear();comment.clear();
      unawaited(run());
    }else if(old.refresh!=widget.refresh){
      if(pending.isEmpty){unawaited(run());}else{again=true;}
    }
  }
  Future<void> run({String action='read',String? reaction,int? reviews,int? comments})async{
    if(pending.isNotEmpty)return;
    final n=++seq,id=widget.listingId,s=widget.s,identity=who;
    final previous=data;
    final expected=txt(previous?['active']);
    final rp=reviews??(action=='review'?1:reviewPage),cp=comments??(action=='comment'?1:commentPage);
    setState((){pending=action;message='';if(action=='react'&&previous!=null&&reaction!=null&&reaction!=expected){final counts={...obj(previous['counts'])};if(_rxLabels.containsKey(expected))counts[expected]=((counts[expected] as int)-1).clamp(0,2147483647);counts[reaction]=(counts[reaction] as int)+1;data={...previous,'active':reaction,'counts':counts};}});
    try{
      if(!FavoriteLedger.validId(id))throw const FormatException('Identificador no válido');
      final body=<String,dynamic>{
        'action':action,'review_page':rp,'comment_page':cp,
        if(action=='react')...{'reaction':reaction,'expected':expected},
        if(action=='review')...{'text':review.text.trim(),'rating':stars},
        if(action=='comment')'text':comment.text.trim(),
      };
      final path='/wp-json/uma-flutter/v1/listings/$id/reactions';
      if(identity=='guest'){
        if(action=='comment'||action=='review')throw const ApiFailure(401);
        final key='uma.public.r1.$id';
        String? guest=s.prefs.getString(key);
        if(guest==null&&action=='react'){
          guest=uuid4();
          if(!await s.prefs.setString(key,guest))throw const ApiFailure(503);
        }
        if(guest!=null)body['guest']=guest;
      }
      if(!mounted||n!=seq||who!=identity)return;
      final result=identity=='guest'?await s.account.api.send('POST',path,body:body):await s.account.call('POST',path,body:body);
      if(!mounted||n!=seq||who!=identity)return;
      final confirmed=checkedListingInteraction(result,id,action:action,selected:reaction);
      setState((){
        if(action=='react'){
          data={...?data,...confirmed};
          message=confirmed['status']=='saved'?'Reacción guardada.':'Ya habías elegido esta reacción.';
        }else{
          data=confirmed;reviewPage=rp;commentPage=cp;
          if(action!='read'){
            (action=='review'?review:comment).clear();
            message=confirmed['status']=='pending'?'Enviado para moderación.':action=='review'?'Reseña publicada.':'Comentario publicado.';
          }
        }
      });
    }catch(error){
      if(mounted&&n==seq)setState((){
        if(action=='react')data=previous;
        final code=error is ApiFailure?error.status:0;
        message=switch(code){
          401=>'Inicia sesión para continuar.',
          403=>'Esta acción no está disponible para tu cuenta.',
          404=>'No se encontró el anuncio o el servicio de interacciones.',
          409=>'Hay cambios o un envío anterior. Actualiza antes de volver a intentarlo.',
          429=>'Espera un momento antes de volver a enviar.',
          _=>action=='read'?'No se pudieron actualizar las interacciones.':'No se pudo confirmar el envío. Actualiza antes de repetirlo.',
        };
      });
    }finally{
      if(mounted&&n==seq){setState(()=>pending='');if(again){again=false;unawaited(run());}}
    }
  }
  Widget pages(bool isReview,int page,bool next){
    void go(int n){unawaited(run(reviews:isReview?n:null,comments:isReview?null:n));}
    return Wrap(children:[
      if(page>1)TextButton(onPressed:pending.isEmpty?()=>go(page-1):null,child:const UmaLabel('Anterior')),
      if(next)TextButton(onPressed:pending.isEmpty?()=>go(page+1):null,child:const UmaLabel('Siguiente')),
    ]);
  }
  @override Widget build(BuildContext context){
    final d=data??<String,dynamic>{},counts=obj(d['counts']);
    final busy=pending.isNotEmpty,connected=widget.s.account.connected;
    final reviews=objs(d['reviews']),comments=objs(d['comments']);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        heading('Reacciones',trailing:IconButton(tooltip:umaLocalize(context,'Actualizar interacciones'),onPressed:busy?null:()=>run(),icon:const Icon(Icons.refresh))),
        if(busy)const LinearProgressIndicator(),
        if(data!=null)SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
          for(final e in _rxLabels.entries)ChoiceChip(
            key:ValueKey('reaction-'+e.key),
            label:Text('${e.value.split(' ').first} ${counts[e.key]}',semanticsLabel:'${umaLocalize(context,e.value)} ${counts[e.key]}'),
            selected:d['active']==e.key,selectedColor:green.withAlpha(40),
            onSelected:busy?null:(_)=>run(action:'react',reaction:e.key),
          )
        ])),
        if(message.isNotEmpty)Semantics(liveRegion:true,child:UmaLabel(message)),
      ])),
      if(data!=null)...[
        gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          heading('Reputación y reseñas'),
          if(d['average'] is num&&d['review_count'] is int&&d['review_count']>0)
            Text('${umaLocalize(context,'Anunciante')} · ${(d['average'] as num).toStringAsFixed(1)}/5 · ${d['review_count']} ${umaLocalize(context,'valoraciones')}'),
          if(reviews.isEmpty)const UmaLabel('Este anuncio todavía no tiene reseñas.'),
          for(final r in reviews)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.star,color:Colors.amber),
            title:Text('${clean(obj(r['author'])['name'])} · ${r['rating']}/5'),subtitle:Text(clean(r['comment']))),
          pages(true,reviewPage,d['more_reviews']==true),
          if(!connected)TextButton(onPressed:()=>openSite(context,'/perfil/'),child:const UmaLabel('Iniciar sesión para valorar o comentar'))
          else if(d['can_review']==true)...[
            const UmaLabel('Tu puntuación'),
            Wrap(children:[for(var i=1;i<=5;i++)IconButton(tooltip:'$i/5',onPressed:busy?null:()=>setState(()=>stars=i),
              icon:Icon(i<=stars?Icons.star:Icons.star_outline,color:Colors.amber.shade800))]),
            TextField(controller:review,enabled:!busy,maxLength:2000,maxLines:3,decoration:const InputDecoration(label:UmaLabel('Tu experiencia (opcional)'))),
            FilledButton(onPressed:busy?null:()=>run(action:'review'),child:const UmaLabel('Publicar reseña')),
          ]else const UmaLabel('No puedes valorar tu propio anuncio ni repetir una valoración al mismo anunciante en 30 días.'),
        ])),
        gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          heading('Comentarios'),
          if(comments.isEmpty)const UmaLabel('No hay comentarios públicos.'),
          for(final c in comments)ListTile(contentPadding:EdgeInsets.zero,title:Text(clean(obj(c['author'])['name'])),subtitle:Text(clean(c['content']))),
          pages(false,commentPage,d['more_comments']==true),
          if(d['comments_open']!=true)const UmaLabel('Los comentarios de este anuncio están cerrados.')
          else if(connected)...[
            TextField(controller:comment,enabled:!busy,maxLength:2000,maxLines:3,decoration:const InputDecoration(label:UmaLabel('Tu comentario'))),
            ValueListenableBuilder<TextEditingValue>(valueListenable:comment,builder:(context,value,_)=>FilledButton(
              onPressed:busy||value.text.trim().isEmpty?null:()=>run(action:'comment'),child:const UmaLabel('Enviar comentario'))),
          ],
        ])),
      ],
    ]);
  }
}
