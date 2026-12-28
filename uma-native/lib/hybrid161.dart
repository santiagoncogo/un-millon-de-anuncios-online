part of 'model.dart';

const hybridPath = '/wp-json/uma-hybrid/v1/home';
const hybridCacheKey = 'uma.native.hybrid.v1';
const hybridServices = ['transport','directories','jobs','community','fleet','publish','marketing','education'];

/// WordPress sends public data only. Never treat a URL or a command as a route.
class HybridHome {
  final List<String> services;
  final String notice;
  final List<({int id, String title})> pages;
  final int recent, featured, viewed;
  final String accent;
  final int radius;
  final bool invitations;
  final int securityBuild;
  const HybridHome._(this.services,this.notice,this.pages,this.recent,this.featured,this.viewed,
      [this.accent='green',this.radius=14,this.invitations=true,this.securityBuild=0]);
  static const defaults = HybridHome._(hybridServices,'',[],20,8,8);
  static HybridHome parse(Obj envelope) {
    const bad = FormatException('Configuración de portada no compatible');
    if (envelope['success'] != true || envelope['schema'] != 1) throw bad;
    final data = obj(envelope['data']);
    final raw = data['services'], links = data['pages'];
    if (raw is! List || raw.isEmpty || raw.length > hybridServices.length ||
        raw.any((s) => !hybridServices.contains(s)) || raw.toSet().length != raw.length ||
        links is! List || links.length > 6) throw bad;
    String plain(dynamic value,int limit) {
      if (value is! String || value.runes.length > limit ||
          RegExp(r'[<>\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(value)) throw bad;
      return value.trim();
    }
    int count(String key) {
      final n = data[key];
      if (n is! int || n<1 || n>24) throw bad;
      return n;
    }
    final seen = <int>{};
    final pages = <({int id,String title})>[];
    for (final item in links) {
      final row = obj(item);
      final id = row['id'];
      final title = plain(row['title'],90);
      if (id is! int || id<1 || id>999999999999 || !seen.add(id) ||
          title.isEmpty || row.length!=2) throw bad;
      pages.add((id:id,title:title));
    }
    return HybridHome._(List<String>.unmodifiable(raw),plain(data['notice'],180),
        List.unmodifiable(pages),count('recent'),count('featured'),count('viewed'),
        const {'green','blue','teal'}.contains(data['accent'])?data['accent'] as String:'green',
        const {8,14,22}.contains(data['radius']) && data['radius'] is int?data['radius'] as int:14,
        data['invitations']!=false,
        data['securityBuild'] is int && (data['securityBuild'] as int)>=0 && (data['securityBuild'] as int)<=999999?data['securityBuild'] as int:0);
  }
  Obj toJson() => {'schema':1,'success':true,'data':{
    'services':services,'notice':notice,'accent':accent,'radius':radius,'invitations':invitations,'securityBuild':securityBuild,'recent':recent,'featured':featured,'viewed':viewed,
    'pages':[for(final p in pages){'id':p.id,'title':p.title}]
  }};
}

class HybridCache {
  HybridHome _home = HybridHome.defaults;
  DateTime? _at;
  HybridHome get current {
    final age = _at==null ? null : DateTime.now().difference(_at!);
    return age==null || age.isNegative || age>=const Duration(hours:24)
        ? HybridHome.defaults : _home;
  }
  void restore(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(hybridCacheKey);
      if (raw==null || raw.length>16384) return;
      final cached = obj(jsonDecode(raw));
      final at = DateTime.parse(txt(cached['at']));
      _home = HybridHome.parse(obj(cached['home']));
      _at = at;
    } catch (_) { clear(); }
  }
  void clear() { _at=null; _home=HybridHome.defaults; }
  String accept(HybridHome value) {
    _home=value;
    _at=DateTime.now().toUtc();
    return jsonEncode({'home':value.toJson(),'at':_at!.toIso8601String()});
  }
}
