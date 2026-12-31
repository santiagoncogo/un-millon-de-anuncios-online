import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/transfer169_io.dart';
void main(){
  test('Sin firmante de Windows no se inicia la transferencia ni se abre el instalador',()async{
    for(final target in ['https://example.invalid/archivo.exe','https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v2.0.27/UMA-2.0.27-Setup-x64.exe']){
      final tx=UmaTransfer169(version:'2.0.27',url:target,size:1024,sha256:'b'*64,signer:'c'*64);
      expect(tx.supported,isFalse);
      await tx.start();tx.pause();await tx.open();
      expect(tx.received,0);
      expect(tx.phase,isNot(anyOf('opened','ready','downloading')));
      tx.dispose();
    }
  });
}
