import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/model.dart';

// Standalone test isolate: widget bindings substitute a fake HTTP client.
void main(){
 test('Read the public UMA site through the same client as Android and Windows',()async{
   final api=PublicApi();
   addTearDown(api.client.close);
   final probe=await api.get(publicRevisionPath);
   expect(publicRevisions(probe).length,4);
   expect(obj(probe['data'])['home'],matches(RegExp(r'^[a-f0-9]{32}$')));
   final config=HybridHome.parse(await api.get(hybridPath));
   expect(config.services,isNotEmpty);
   print('Public WordPress settings accepted: ${config.services.length} services');
 });
}
