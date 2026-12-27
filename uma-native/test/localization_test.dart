import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;

void main() {
  test("Traducciones de estados y campos secundarios", () {
    expect(umaTranslate("fr","Anunciante"), "Annonceur");
    expect(umaTranslate("en","Anunciante"), "Advertiser");
    expect(umaTranslate("pt","Anunciante"), "Anunciante");
    expect(umaTranslate("zh","Anunciante"), "发布者");
    expect(umaTranslate("ar","Anunciante"), "المُعلِن");
    expect(umaTranslate("fr","No se pudo consultar la comunidad. Actualiza para reintentar."), "La communauté est indisponible. Actualisez pour réessayer.");
    expect(umaTranslate("en","No se pudo consultar la comunidad. Actualiza para reintentar."), "Could not load the community. Refresh to retry.");
    expect(umaTranslate("pt","No se pudo consultar la comunidad. Actualiza para reintentar."), "Não foi possível carregar a comunidade. Atualize para tentar novamente.");
    expect(umaTranslate("zh","No se pudo consultar la comunidad. Actualiza para reintentar."), "无法加载社区，请刷新重试。");
    expect(umaTranslate("ar","No se pudo consultar la comunidad. Actualiza para reintentar."), "تعذر تحميل المجتمع. حدّث الصفحة للمحاولة مجددًا.");
    expect(umaTranslate("fr","No se pudo consultar tus solicitudes."), "Impossible de consulter vos demandes.");
    expect(umaTranslate("en","No se pudo consultar tus solicitudes."), "Could not load your requests.");
    expect(umaTranslate("pt","No se pudo consultar tus solicitudes."), "Não foi possível consultar os seus pedidos.");
    expect(umaTranslate("zh","No se pudo consultar tus solicitudes."), "无法查看您的请求。");
    expect(umaTranslate("ar","No se pudo consultar tus solicitudes."), "تعذر عرض طلباتك.");
    expect(umaTranslate("fr","Teléfono no válido"), "Numéro de téléphone non valide");
    expect(umaTranslate("en","Teléfono no válido"), "Invalid phone number");
    expect(umaTranslate("pt","Teléfono no válido"), "Número de telefone inválido");
    expect(umaTranslate("zh","Teléfono no válido"), "电话号码无效");
    expect(umaTranslate("ar","Teléfono no válido"), "رقم الهاتف غير صالح");
    expect(umaTranslate("fr","Sin cuenta conectada"), "Aucun compte connecté");
    expect(umaTranslate("en","Sin cuenta conectada"), "No account connected");
    expect(umaTranslate("pt","Sin cuenta conectada"), "Nenhuma conta ligada");
    expect(umaTranslate("zh","Sin cuenta conectada"), "未登录账号");
    expect(umaTranslate("ar","Sin cuenta conectada"), "لا يوجد حساب متصل");
    expect(umaTranslate("fr","Sincronizando favoritos…"), "Synchronisation des favoris…");
    expect(umaTranslate("en","Sincronizando favoritos…"), "Syncing favorites…");
    expect(umaTranslate("pt","Sincronizando favoritos…"), "A sincronizar favoritos…");
    expect(umaTranslate("zh","Sincronizando favoritos…"), "正在同步收藏…");
    expect(umaTranslate("ar","Sincronizando favoritos…"), "جارٍ مزامنة المفضلة…");
    expect(umaTranslate("fr","Otro dispositivo cambió un favorito. Se conserva el estado del servidor; puedes cambiarlo otra vez."), "Un autre appareil a modifié un favori. La version du serveur a été conservée. Vous pouvez la modifier à nouveau.");
    expect(umaTranslate("en","Otro dispositivo cambió un favorito. Se conserva el estado del servidor; puedes cambiarlo otra vez."), "Another device changed a favorite. We kept the server version. You can change it again.");
    expect(umaTranslate("pt","Otro dispositivo cambió un favorito. Se conserva el estado del servidor; puedes cambiarlo otra vez."), "Outro dispositivo alterou um favorito. Mantivemos a versão do servidor. Pode voltar a alterá-la.");
    expect(umaTranslate("zh","Otro dispositivo cambió un favorito. Se conserva el estado del servidor; puedes cambiarlo otra vez."), "其他设备修改了收藏。已保留服务器上的状态，您可以再次更改。");
    expect(umaTranslate("ar","Otro dispositivo cambió un favorito. Se conserva el estado del servidor; puedes cambiarlo otra vez."), "غيّر جهاز آخر أحد العناصر المفضلة. احتفظنا بنسخة الخادم ويمكنك تعديلها مجددًا.");
  });
  test('Formularios, catálogos y notificaciones traducen etiquetas sin cambiar identificadores', () {
    for (final lang in ['fr','en','pt','zh','ar']) {
      for (final source in ['Buscar','No se pudo completar la comprobación.',
        'Usuario o contraseña incorrectos.','Plazas no válidas','Cambio de aceite',
        'Solicitud n.º 983 registrada en UMA. Consulta su estado en Mi cuenta.']) {
        expect(umaTranslate(lang,source),isNot(source),reason:'$lang  $source');
      }
      expect(umaTranslate(lang,'Ficha n.º 502 recibida. Está pendiente de revisión.'),contains('502'));
      expect(umaTranslate(lang,'Registro n.º 121 recibido. Estado: pendiente de revisión.'),contains('121'));
      expect(umaTranslate(lang,'ABC91345E7AF'),'ABC91345E7AF');
      expect(umaTranslate(lang,'Mi negocio en Malabo'),'Mi negocio en Malabo');
    }
    expect(umaTranslate('en','Canal de avisos: Habilitado'),'Alert channel: Enabled');
    expect(umaTranslate('en','Última recepción: 11:34 · Canal bloqueado'),'Last received: 11:34 · Channel blocked');
    expect(umaTranslate('en','Ver anuncios: Vehículos'),startsWith('View ads: '));
    expect(umaTranslate('es','Canal de avisos: Habilitado'),'Canal de avisos: Habilitado');
  });

  test('Localiza etiquetas, respeta los campos obligatorios y los textos desconocidos', () {
    expect(umaTranslate('en', 'Transporte y movilidad'), 'Transport and mobility');
    expect(umaTranslate('en', 'Precio *'), 'Price *');
    expect(umaTranslate('es', 'Precio *'), 'Precio *');
    expect(umaTranslate('ar', 'Pasajeros'), 'الركاب');
    expect(umaTranslate('de', 'Pasajeros'), 'Pasajeros');
    const text = 'Anuncio personal de transporte en Malabo';
    expect(umaTranslate('ar', text), text);
  });
  testWidgets('Las seis lenguas cambian en pantalla y solo el árabe activa RTL', (tester) async {
    const languages = ['es','fr','en','pt','zh','ar','es'];
    const labels = ['Pasajeros','Passagers','Passengers','Passageiros','乘客','الركاب','Pasajeros'];
    for (int i = 0; i < languages.length; i++) {
      final lang = languages[i];
      await tester.pumpWidget(MaterialApp(
        locale: Locale(lang),
        supportedLocales: const [Locale('es'),Locale('fr'),Locale('en'),Locale('pt'),Locale('zh'),Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (c, child) => UmaLocaleScope(lang: lang, child: child!),
        home: const Scaffold(body: UmaLabel('Pasajeros')),
      ));
      await tester.pumpAndSettle();
      expect(find.text(labels[i]), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(UmaLabel))),
        lang == 'ar' ? TextDirection.rtl : TextDirection.ltr);
    }
  });
}
