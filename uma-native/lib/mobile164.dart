part of 'main.dart';

// The same Flutter app is deployed on WordPress. Open the current web build
// in a browser-owned tab, without exporting native credentials or drafts.
Uri mobileUri164(String language) => Uri.https(host, '/', {
  if (const {'es','fr','en','pt','zh','ar'}.contains(language)) 'mv_lang': language,
});

Widget mobileWeb164(UmaStore store, VoidCallback close) => Builder(
  builder: (context) => ListTile(
    dense: true,
    leading: const Icon(Icons.language_outlined, color: green),
    title: const UmaLabel('Vista web móvil'),
    subtitle: const UmaLabel('Ver los últimos cambios de la web'),
    onTap: () async {
      final messenger = ScaffoldMessenger.of(context);
      final url = mobileUri164(store.lang);
      if (!store.online) {
        messenger.showSnackBar(const SnackBar(content: UmaLabel('La vista web requiere conexión. Puedes seguir usando UMA.')));
        return;
      }
      close();
      try {
        if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) return;
      } catch (_) {}
      try {
        if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
      } catch (_) {}
      if (messenger.mounted) {
        messenger.showSnackBar(const SnackBar(content: UmaLabel('No se pudo abrir la vista web móvil.')));
      }
    },
  ),
);
