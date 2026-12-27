import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';
void main(){
 test('Only actual WhatsApp channel and group links are accepted',(){
  expect(safeWhatsAppCommunity('https://whatsapp.com/channel/0029Vb4Td7872WTqgHNwqs13','channel'),isTrue);
  expect(safeWhatsAppCommunity('https://chat.whatsapp.com/LAgZCvd7Pf8JNUUUV44SrF','group'),isTrue);
  for(final v in ['https://whatsapp.com.evil.example/channel/abcd','http://whatsapp.com/channel/abcd','https://user@whatsapp.com/channel/abcd','https://whatsapp.com/channel/a/extra']){expect(safeWhatsAppCommunity(v,'channel'),isFalse);}
  expect(safeWhatsAppCommunity('https://whatsapp.com/channel/abcd','group'),isFalse);
 });
 test('Moderated endpoints use only the specific allowlisted paths',(){
   expect(allowedPrivate('/wp-json/uma-flutter/v1/community/submit','POST'),isTrue);
   expect(allowedPrivate('/wp-json/uma-flutter/v1/transport/request','POST'),isTrue);
   expect(allowedPrivate('/wp-json/uma-flutter/v1/community/submit','GET'),isFalse);
   expect(allowedPrivate('/wp-json/uma-flutter/v1/transport/request/123','POST'),isFalse);
   expect(permittedRoute('/asistente-local/'),isFalse);
 });
 test('Language selection displays the requested flags',(){expect(languageFlag('es'),'🇪🇸');expect(languageFlag('fr'),'🇫🇷');expect(languageFlag('en'),'🇺🇸');});
}
