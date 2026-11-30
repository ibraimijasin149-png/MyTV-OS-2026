import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crypto/crypto.dart';

void main() => runApp(const MyTvOsApp());

const _gold = Color(0xFFD7B66D);
const _glass = Color(0x22FFFFFF);
const _nativeApps = MethodChannel('mytvos/apps');

class MyTvOsApp extends StatelessWidget {
  const MyTvOsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MyTV OS',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xFF101216),
      colorScheme: const ColorScheme.dark(primary: _gold, surface: Color(0xFF191D23)),
    ),
    home: const IntroGate(),
  );
}

class IntroGate extends StatefulWidget {
  const IntroGate({super.key});
  @override State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate> {
  int stage = 0;
  Timer? transition;

  @override
  void initState() {
    super.initState();
    transition = Timer(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      setState(() => stage = 1);
      transition = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => stage = 2);
      });
    });
  }

  @override
  void dispose() {
    transition?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (stage == 2) return const HomeScreen();
    return Scaffold(
      backgroundColor: stage == 0 ? const Color(0xFF101216) : const Color(0xFFF7F7F5),
      body: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 650),
          child: stage == 0
              ? const Text('Hello', key: ValueKey('hello'),
                  style: TextStyle(color: Colors.white, fontSize: 42,
                    fontWeight: FontWeight.w300, letterSpacing: 5))
              : Column(key: const ValueKey('brand'), mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('MyTV', style: TextStyle(fontSize: 54,
                      height: 1, fontWeight: FontWeight.w300,
                      letterSpacing: 3, color: Color(0xFF9A9DA2))),
                    const SizedBox(height: 5),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 48, height: 2, color: _gold),
                      const SizedBox(width: 10),
                      const Text('OS', style: TextStyle(fontSize: 37,
                        height: 1, fontWeight: FontWeight.w300,
                        letterSpacing: 8, color: Color(0xFF9A9DA2))),
                      const SizedBox(width: 10),
                      Container(width: 48, height: 2, color: _gold),
                    ]),
                  ]),
        ),
      ),
    );
  }
}

class TvApp {
  final String name;
  final String packageName;
  final String? icon;
  const TvApp(this.name, this.packageName, [this.icon]);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _fallback = <TvApp>[
    TvApp('YouTube','com.google.android.youtube'),
    TvApp('Netflix','com.netflix.mediaclient'),
    TvApp('Prime Video','com.amazon.avod.thirdpartyclient'),
    TvApp('Disney+','com.disney.disneyplus'),
    TvApp('Spotify','com.spotify.music'),
  ];
  List<TvApp> installedApps = _fallback;
  List<String> favorites = [];
  int selected = 0;
  int menu = -1;
  int page = 0;
  Color background = const Color(0xFF101216);
  Color? previewBackground;
  String clock = '';
  Timer? clockTimer;
  final focus = FocusNode();
  static const _favoritesKey = 'mytv_favorites_v1';
  static const _backgroundKey = 'mytv_background_v1';
  static const _profilesKey = 'mytv_profiles_v1';
  List<Map<String, dynamic>> profiles = [];
  String activeProfileId = 'main';
  String get activeProfileName => profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'name': 'Principale'})['name'] as String;

  @override void initState() {
    super.initState();
    _updateClock();
    clockTimer = Timer.periodic(const Duration(seconds: 15), (_) => _updateClock());
    _loadPreferences();
    _loadApps();
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
  }
  @override void dispose() { clockTimer?.cancel(); focus.dispose(); super.dispose(); }

  void _updateClock() {
    final now = TimeOfDay.now();
    final value = '${now.hour.toString().padLeft(2,'0')}:${now.minute.toString().padLeft(2,'0')}';
    if (mounted) setState(() => clock = value);
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final savedFavorites = prefs.getStringList(_favoritesKey);
    final savedBackground = prefs.getInt(_backgroundKey);
    final encodedProfiles = prefs.getString(_profilesKey);
    if (encodedProfiles != null) {
      try {
        final decoded = jsonDecode(encodedProfiles) as List<dynamic>;
        profiles = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {
        profiles = [];
      }
    }
    if (profiles.isEmpty) {
      profiles = [{'id': 'main', 'name': 'Principale', 'avatar': '👤',
        'favorites': savedFavorites ?? <String>[], 'background': savedBackground ?? background.toARGB32()}];
    }
    activeProfileId = prefs.getString('mytv_active_profile_v1') ?? (profiles.first['id'] as String);
    final active = profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => profiles.first);
    setState(() {
      activeProfileId = active['id'] as String;
      favorites = List<String>.from(active['favorites'] as List? ?? savedFavorites ?? []);
      final colorValue = active['background'] as int? ?? savedBackground;
      if (colorValue != null) background = Color(colorValue);
    });
    await _saveProfiles();
  }

  Future<void> _saveProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final active = profiles.indexWhere((p) => p['id'] == activeProfileId);
    if (active >= 0) {
      profiles[active]['favorites'] = List<String>.from(favorites);
      profiles[active]['background'] = background.toARGB32();
    }
    await prefs.setString(_profilesKey, jsonEncode(profiles));
    await prefs.setString('mytv_active_profile_v1', activeProfileId);
    await prefs.setStringList(_favoritesKey, favorites);
    await prefs.setInt(_backgroundKey, background.toARGB32());
  }

  Future<void> _saveFavorites() => _saveProfiles();
  Future<void> _saveBackground() => _saveProfiles();

  String _pinHash(String pin) => sha256.convert(utf8.encode(pin)).toString();

  Future<String?> _askPin({String title = 'Inserisci PIN', bool create = false}) async {
    final controller = TextEditingController();
    String? result;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(
            hintText: create ? 'PIN di 4–6 cifre (facoltativo)' : 'PIN',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annulla')),
          FilledButton(onPressed: () {
            final value = controller.text.trim();
            if (create && value.isEmpty) {
              result = '';
              Navigator.pop(dialogContext);
            } else if (RegExp(r'^\d{4,6}).hasMatch(value)) {
              result = value;
              Navigator.pop(dialogContext);
            }
          }, child: const Text('Conferma')),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _switchProfile(Map<String, dynamic> profile, BuildContext dialogContext) async {
    final storedHash = profile['pinHash'] as String?;
    if (storedHash != null && storedHash.isNotEmpty) {
      final pin = await _askPin();
      if (pin == null || _pinHash(pin) != storedHash) {
        if (mounted && pin != null) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN non corretto')));
        }
        return;
      }
    }
    await _saveProfiles();
    final id = profile['id'] as String;
    final list = List<String>.from(profile['favorites'] as List? ?? []);
    final color = profile['background'] as int?;
    if (!mounted) return;
    setState(() {
      activeProfileId = id;
      favorites = list;
      background = color == null ? const Color(0xFF101216) : Color(color);
      selected = 0;
      menu = -1;
    });
    await _saveProfiles();
    if (dialogContext.mounted) Navigator.pop(dialogContext);
  }

  Future<void> _editProfile(Map<String, dynamic> profile, StateSetter refresh) async {
    final name = TextEditingController(text: profile['name'] as String? ?? '');
    final pin = TextEditingController();
    String avatar = profile['avatar'] as String? ?? '👤';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: const Text('Modifica profilo'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, maxLength: 18, decoration: const InputDecoration(labelText: 'Nome')),
          DropdownButtonFormField<String>(
            value: avatar,
            decoration: const InputDecoration(labelText: 'Avatar'),
            items: ['👤','👨','👩','🧒','👧','🧑'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) update(() => avatar = v); },
          ),
          TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
            decoration: const InputDecoration(labelText: 'Nuovo PIN (vuoto = senza PIN)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(onPressed: () async {
            final n = name.text.trim();
            if (n.isEmpty) return;
            profile['name'] = n;
            profile['avatar'] = avatar;
            final value = pin.text.trim();
            if (value.isEmpty) {
              profile.remove('pinHash');
            } else if (RegExp(r'^\\d{4,6}$').hasMatch(value)) {
              profile['pinHash'] = _pinHash(value);
            } else {
              return;
            }
            await _saveProfiles();
            refresh(() {});
            if (ctx.mounted) Navigator.pop(ctx);
          }, child: const Text('Salva')),
        ],
      )),
    );
    name.dispose();
    pin.dispose();
  }

  Future<void> _showProfiles() async {
    final nameController = TextEditingController();
    final pinController = TextEditingController();
    String newAvatar = '👤';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          backgroundColor: const Color(0xFF202630),
          title: const Text('Profili'),
          content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...profiles.map((profile) => ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.white12,
                child: Text(profile['avatar'] as String? ?? '👤', style: const TextStyle(fontSize: 20)),
              ),
              title: Text(profile['name'] as String? ?? 'Profilo'),
              subtitle: Text(profile['pinHash'] == null ? 'Senza PIN' : 'Protetto da PIN'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Modifica', onPressed: () => _editProfile(profile, refresh), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: 'Elimina', onPressed: profiles.length <= 1 ? null : () async {
                  final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                    title: const Text('Eliminare profilo?'),
                    content: Text('Vuoi eliminare “${profile['name']}”?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Elimina')),
                    ],
                  ));
                  if (confirm == true) {
                    setState(() {
                      profiles.removeWhere((p) => p['id'] == profile['id']);
                      if (activeProfileId == profile['id']) {
                        final fallback = profiles.first;
                        activeProfileId = fallback['id'] as String;
                        favorites = List<String>.from(fallback['favorites'] as List? ?? []);
                        background = Color(fallback['background'] as int? ?? const Color(0xFF101216).toARGB32());
                      }
                    });
                    await _saveProfiles();
                    refresh(() {});
                  }
                }, icon: const Icon(Icons.delete_outline)),
              ]),
              onTap: () => _switchProfile(profile, dialogContext),
            )),
            const Divider(),
            TextField(controller: nameController, maxLength: 18,
              decoration: const InputDecoration(labelText: 'Nome nuovo profilo', hintText: 'Es. Bambini')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: newAvatar,
              decoration: const InputDecoration(labelText: 'Avatar'),
              items: ['👤', '👨', '👩', '🧒', '👧', '🧑']
                  .map((avatar) => DropdownMenuItem(value: avatar, child: Text(avatar, style: const TextStyle(fontSize: 22))))
                  .toList(),
              onChanged: (value) { if (value != null) refresh(() => newAvatar = value); },
            ),
            TextField(controller: pinController, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
              decoration: const InputDecoration(labelText: 'PIN facoltativo (4–6 cifre)')),
          ]))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi')),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final pin = pinController.text.trim();
                if (name.isEmpty || profiles.length >= 6 ||
                    (pin.isNotEmpty && !RegExp(r'^\\d{4,6}$').hasMatch(pin))) return;
                final id = DateTime.now().microsecondsSinceEpoch.toString();
                setState(() {
                  final profile = <String, dynamic>{
                    'id': id, 'name': name, 'avatar': newAvatar,
                    'favorites': <String>[], 'background': const Color(0xFF101216).toARGB32(),
                  };
                  if (pin.isNotEmpty) profile['pinHash'] = _pinHash(pin);
                  profiles.add(profile);
                  activeProfileId = id;
                  favorites = [];
                  background = const Color(0xFF101216);
                  selected = 0;
                });
                await _saveProfiles();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Crea profilo'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    pinController.dispose();
  }

  Future<void> _loadApps() async {
    try {
      final raw = await _nativeApps.invokeMethod<List<dynamic>>('getApps');
      if (raw == null || !mounted) return;
      final found = raw.map((e) => TvApp(e['name'] as String, e['packageName'] as String, e['icon'] as String?)).toList();
      setState(() {
        installedApps = found;
        if (favorites.isEmpty) {
          favorites = _fallback.map((a) => a.packageName).where((p) => found.any((a) => a.packageName == p)).take(5).toList();
          if (favorites.isEmpty) favorites = found.take(5).map((a) => a.packageName).toList();
        } else {
          favorites = favorites.where((p) => found.any((a) => a.packageName == p)).take(5).toList();
        }
        if (selected >= found.length) selected = 0;
      });
      _saveFavorites();
    } on PlatformException {
      // Preview mode: keep the sample app tiles when native discovery is unavailable.
    }
  }

  Future<void> _launch(TvApp app) async {
    try { await _nativeApps.invokeMethod('launchApp', {'packageName': app.packageName}); }
    on PlatformException { }
  }

  void _key(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final k = event.logicalKey;
    var action = -1;
    setState(() {
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (menu >= 0) menu = -1; else menu = 0;
      } else if (k == LogicalKeyboardKey.arrowRight) {
        if (menu >= 0) menu = -1;
        else if (installedApps.isNotEmpty) selected = (selected + 1) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowDown) {
        if (menu >= 0) menu = (menu + 1) % 5;
        else if (installedApps.isNotEmpty) selected = (selected + 5) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowUp) {
        if (menu >= 0) menu = (menu + 4) % 5;
        else if (installedApps.isNotEmpty) selected = (selected - 5 + installedApps.length) % installedApps.length;
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
        if (page == 1) { page = 0; previewBackground = null; } else menu = -1;
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.select) {
        if (menu >= 0) {
          action = menu;
          if (menu == 0 || menu == 1) page = 0;
          if (menu == 4) { page = 1; previewBackground = null; }
          menu = -1;
        } else if (installedApps.isNotEmpty) {
          action = 5;
        }
      }
    });
    if (action == 2) _showAppSearch();
    if (action == 3) _showFavorites();
    if (action == 5 && installedApps.isNotEmpty) _launch(installedApps[selected]);
  }

  List<TvApp> get favoriteApps => favorites.map((p) => installedApps.where((a) => a.packageName == p).firstOrNull).whereType<TvApp>().toList();
  Future<void> _showAppSearch() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final query = controller.text.trim().toLowerCase();
          final matches = installedApps.where((app) => app.name.toLowerCase().contains(query)).take(8).toList();
          return AlertDialog(
            backgroundColor: const Color(0xFF202630),
            title: const Text('Cerca applicazioni'),
            content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => refresh(() {}),
                decoration: const InputDecoration(
                  hintText: 'Scrivi il nome di un’app',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 12),
              if (matches.isEmpty) const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)),
              ),
              for (final app in matches)
                ListTile(
                  dense: true,
                  leading: app.icon == null ? const Icon(Icons.apps) :
                    Image.memory(base64Decode(app.icon!), width: 32, height: 32),
                  title: Text(app.name),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _launch(app);
                  },
                ),
            ])),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi'))],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _showFavorites() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: const Text('Gestisci preferiti'),
        content: SizedBox(width: 420, child: ListView(
          shrinkWrap: true,
          children: installedApps.map((app) {
            final chosen = favorites.contains(app.packageName);
            return CheckboxListTile(
              value: chosen,
              title: Text(app.name),
              secondary: app.icon == null ? const Icon(Icons.apps) :
                Image.memory(base64Decode(app.icon!), width: 30, height: 30),
              onChanged: (value) {
                setState(() {
                  if (value == true && favorites.length < 5) {
                    favorites.add(app.packageName);
                  } else if (value == false) {
                    favorites.remove(app.packageName);
                  }
                });
                _saveFavorites();
                Navigator.pop(dialogContext);
                _showFavorites();
              },
            );
          }).toList(),
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fine'))],
      ),
    );
  }



  @override Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return KeyboardListener(
      focusNode: focus, onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: previewBackground ?? background,
        body: SafeArea(child: Stack(children: [
          Positioned.fill(child: Padding(
            padding: EdgeInsets.fromLTRB(size.width * .055, 26, size.width * .055, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('MyTV', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w300, letterSpacing: 2.4)),
                const SizedBox(width: 7), Container(width: 25, height: 2, color: _gold),
                const Spacer(), Text(clock, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, letterSpacing: 1.4)),
                const SizedBox(width: 18),
                GestureDetector(
                  onTap: _showProfiles,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CircleAvatar(radius: 17, backgroundColor: const Color(0xFF343A43),
                      child: Text(profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                        style: const TextStyle(fontSize: 17))),
                    const SizedBox(width: 7),
                    Text(activeProfileName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ),
              ]),
              const SizedBox(height: 36),
              const Text('I tuoi preferiti', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 15),
              SizedBox(height: size.height * .19, child: favoriteApps.isEmpty
                ? const Align(alignment: Alignment.centerLeft, child: Text('Le app preferite appariranno qui', style: TextStyle(color: Colors.white38)))
                : ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: true,
                    itemCount: favoriteApps.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = favorites.removeAt(oldIndex);
                        favorites.insert(newIndex, item);
                      });
                      _saveFavorites();
                    },
                    itemBuilder: (context, index) {
                      final app = favoriteApps[index];
                      return SizedBox(
                        key: ValueKey(app.packageName),
                        width: size.width * .165,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _AppTile(app: app, active: installedApps.indexOf(app) == selected, large: true,
                            onTap: () { setState(() => selected = installedApps.indexOf(app)); _launch(app); }),
                        ),
                      );
                    },
                  )),
              const SizedBox(height: 31),
              const Text('Applicazioni', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 17),
              Expanded(child: installedApps.isEmpty
                ? const Center(child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)))
                : GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, childAspectRatio: 1.5, crossAxisSpacing: 18, mainAxisSpacing: 18),
                  itemCount: installedApps.length,
                  itemBuilder: (context, i) => _AppTile(app: installedApps[i], active: selected == i,
                    onTap: () { setState(() => selected = i); _launch(installedApps[i]); }),
                )),
            ]),
          )),
          if (menu >= 0) Positioned.fill(child: GestureDetector(
            onTap: () => setState(() => menu = -1),
            child: Container(color: Colors.black.withValues(alpha: .42)),
          )),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            left: menu >= 0 ? 0 : -276,
            top: 0, bottom: 0, width: 276,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xF01A1F27),
                border: Border(right: BorderSide(color: _gold.withValues(alpha: .22))),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 28, offset: Offset(8, 0))],
              ),
              padding: const EdgeInsets.fromLTRB(20, 30, 16, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _showProfiles,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .055),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: .09)),
                    ),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: const Color(0xFF414A56),
                        child: Text(
                          profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                          style: const TextStyle(fontSize: 21),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(activeProfileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 3),
                        const Text('Profilo attivo  ·  Cambia', style: TextStyle(fontSize: 10, color: Colors.white54)),
                      ])),
                      const Icon(Icons.expand_more, color: Colors.white54, size: 18),
                    ]),
                  ),
                ),
                const SizedBox(height: 34),
                const Padding(
                  padding: EdgeInsets.only(left: 12, bottom: 12),
                  child: Text('MENU', style: TextStyle(fontSize: 10, letterSpacing: 2, color: Colors.white38, fontWeight: FontWeight.w600)),
                ),
                for (final item in const [
                  (Icons.home_rounded, 'Home'),
                  (Icons.apps_rounded, 'Applicazioni'),
                  (Icons.search_rounded, 'Cerca'),
                  (Icons.star_rounded, 'Preferiti'),
                  (Icons.tune_rounded, 'Impostazioni'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            menu = -1;
                            if (item.$2 == 'Impostazioni') { page = 1; previewBackground = null; }
                            if (item.$2 == 'Home' || item.$2 == 'Applicazioni') page = 0;
                          });
                          if (item.$2 == 'Cerca') _showAppSearch();
                          if (item.$2 == 'Preferiti') _showFavorites();
                        },
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: BoxDecoration(
                            color: (item.$2 == 'Impostazioni' && page == 1) ||
                                (item.$2 != 'Impostazioni' && item.$2 != 'Cerca' && item.$2 != 'Preferiti' && page == 0 && item.$2 == 'Home')
                              ? _gold.withValues(alpha: .13) : Colors.white.withValues(alpha: .025),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: (item.$2 == 'Impostazioni' && page == 1) ? _gold.withValues(alpha: .35) : Colors.white.withValues(alpha: .055)),
                          ),
                          child: Row(children: [
                            Icon(item.$1, size: 20,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white70),
                            const SizedBox(width: 14),
                            Text(item.$2, style: TextStyle(fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white.withValues(alpha: .9))),
                            const Spacer(),
                            if (item.$2 == 'Impostazioni' && page == 1)
                              const Icon(Icons.circle, size: 6, color: _gold),
                          ]),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Container(height: 1, color: Colors.white.withValues(alpha: .08)),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: Text('MyTV OS 2026', style: TextStyle(fontSize: 11, color: Colors.white38, letterSpacing: .7)),
                ),
              ]),
            )),
          if (page == 1) Positioned.fill(child: Container(
            color: previewBackground ?? background,
            padding: const EdgeInsets.all(40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('Impostazioni', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
                const Spacer(),
                IconButton(onPressed: () => setState(() { previewBackground = null; page = 0; }), icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 8),
              Text('Profilo: $activeProfileName', style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 28),
              const Text('Aspetto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('Scegli uno sfondo e guarda l’anteprima prima di salvarlo.', style: TextStyle(color: Colors.white60)),
              const SizedBox(height: 18),
              Wrap(spacing: 14, runSpacing: 14, children: [
                for (final c in const [
                  Color(0xFF101216), Color(0xFF123B42), Color(0xFF33254B),
                  Color(0xFF45484D), Color(0xFF7A6546), Color(0xFFE8E7E2),
                  Color(0xFF18304A), Color(0xFF4A2636), Color(0xFF263B2F),
                  Color(0xFFB7C5CC), Color(0xFF202A38), Color(0xFFD8C9AD),
                ])
                  GestureDetector(
                    onTap: () => setState(() => previewBackground = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 58, height: 58,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (previewBackground ?? background).toARGB32() == c.toARGB32() ? _gold : Colors.white38,
                          width: (previewBackground ?? background).toARGB32() == c.toARGB32() ? 2.5 : 1,
                        ),
                      ),
                      child: (previewBackground ?? background).toARGB32() == c.toARGB32()
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                    ),
                  ),
              ]),
              const Spacer(),
              const Text('Le applicazioni installate vengono rilevate automaticamente.', style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 16),
              Wrap(spacing: 12, children: [
                OutlinedButton(
                  onPressed: () => setState(() => previewBackground = null),
                  child: const Text('Annulla anteprima'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Ripristinare lo sfondo?'),
                        content: const Text('Lo sfondo di questo profilo tornerà al colore predefinito.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ripristina')),
                        ],
                      ),
                    );
                    if (confirm == true && mounted) {
                      setState(() {
                        background = const Color(0xFF101216);
                        previewBackground = null;
                      });
                      await _saveBackground();
                    }
                  },
                  child: const Text('Ripristina'),
                ),
                FilledButton(
                  onPressed: () async {
                    setState(() {
                      if (previewBackground != null) background = previewBackground!;
                      previewBackground = null;
                      page = 0;
                    });
                    await _saveBackground();
                  },
                  child: const Text('Salva sfondo'),
                ),
              ]),
            ]),
          )),
        ])),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  final TvApp app; final bool active; final bool large; final VoidCallback onTap;
  const _AppTile({required this.app, required this.active, required this.onTap, this.large = false});
  Color _colorFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube')) return const Color(0xFFFF3333);
    if (n.contains('netflix')) return const Color(0xFFE50914);
    if (n.contains('prime')) return const Color(0xFF36A9E8);
    if (n.contains('disney')) return const Color(0xFF6D8BFF);
    if (n.contains('spotify')) return const Color(0xFF1DB954);
    return const Color(0xFFD7DCE4);
  }
  IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube') || n.contains('video')) return Icons.play_circle_outline;
    if (n.contains('netflix') || n.contains('movie')) return Icons.movie_outlined;
    if (n.contains('music') || n.contains('spotify')) return Icons.music_note_rounded;
    if (n.contains('settings')) return Icons.settings_rounded;
    if (n.contains('browser') || n.contains('internet') || n.contains('chrome')) return Icons.language_rounded;
    return Icons.apps_rounded;
  }
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 180), curve: Curves.easeOut,
      transform: Matrix4.identity()..scale(active ? 1.055 : 1.0),
      decoration: BoxDecoration(
        color: active ? Colors.white.withValues(alpha: .14) : _glass,
        borderRadius: BorderRadius.circular(large ? 21 : 17),
        border: Border.all(color: active ? _gold.withValues(alpha: .85) : Colors.white.withValues(alpha: .10), width: active ? 1.4 : 1),
        boxShadow: active ? [BoxShadow(color: _gold.withValues(alpha: .13), blurRadius: 22, spreadRadius: 1)] : const [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active) Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
            child: Text(
              app.name,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          if (app.icon != null && app.icon!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(large ? 15 : 12),
              child: Image.memory(
                base64Decode(app.icon!),
                width: active ? (large ? 62 : 46) : (large ? 76 : 58),
                height: active ? (large ? 62 : 46) : (large ? 76 : 58),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
              ),
            )
          else
            Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
        ],
      ),
    ),
  );
}
).hasMatch(value)) {
              result = value;
              Navigator.pop(dialogContext);
            }
          }, child: const Text('Conferma')),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _switchProfile(Map<String, dynamic> profile, BuildContext dialogContext) async {
    final storedHash = profile['pinHash'] as String?;
    if (storedHash != null && storedHash.isNotEmpty) {
      final pin = await _askPin();
      if (pin == null || _pinHash(pin) != storedHash) {
        if (mounted && pin != null) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN non corretto')));
        }
        return;
      }
    }
    await _saveProfiles();
    final id = profile['id'] as String;
    final list = List<String>.from(profile['favorites'] as List? ?? []);
    final color = profile['background'] as int?;
    if (!mounted) return;
    setState(() {
      activeProfileId = id;
      favorites = list;
      background = color == null ? const Color(0xFF101216) : Color(color);
      selected = 0;
      menu = -1;
    });
    await _saveProfiles();
    if (dialogContext.mounted) Navigator.pop(dialogContext);
  }

  Future<void> _editProfile(Map<String, dynamic> profile, StateSetter refresh) async {
    final name = TextEditingController(text: profile['name'] as String? ?? '');
    final pin = TextEditingController();
    String avatar = profile['avatar'] as String? ?? '👤';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: const Text('Modifica profilo'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, maxLength: 18, decoration: const InputDecoration(labelText: 'Nome')),
          DropdownButtonFormField<String>(
            value: avatar,
            decoration: const InputDecoration(labelText: 'Avatar'),
            items: ['👤','👨','👩','🧒','👧','🧑'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) update(() => avatar = v); },
          ),
          TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
            decoration: const InputDecoration(labelText: 'Nuovo PIN (vuoto = senza PIN)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(onPressed: () async {
            final n = name.text.trim();
            if (n.isEmpty) return;
            profile['name'] = n;
            profile['avatar'] = avatar;
            final value = pin.text.trim();
            if (value.isEmpty) {
              profile.remove('pinHash');
            } else if (RegExp(r'^\d{4,6}).hasMatch(value)) {
              profile['pinHash'] = _pinHash(value);
            } else {
              return;
            }
            await _saveProfiles();
            refresh(() {});
            if (ctx.mounted) Navigator.pop(ctx);
          }, child: const Text('Salva')),
        ],
      )),
    );
    name.dispose();
    pin.dispose();
  }

  Future<void> _showProfiles() async {
    final nameController = TextEditingController();
    final pinController = TextEditingController();
    String newAvatar = '👤';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          backgroundColor: const Color(0xFF202630),
          title: const Text('Profili'),
          content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...profiles.map((profile) => ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.white12,
                child: Text(profile['avatar'] as String? ?? '👤', style: const TextStyle(fontSize: 20)),
              ),
              title: Text(profile['name'] as String? ?? 'Profilo'),
              subtitle: Text(profile['pinHash'] == null ? 'Senza PIN' : 'Protetto da PIN'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Modifica', onPressed: () => _editProfile(profile, refresh), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: 'Elimina', onPressed: profiles.length <= 1 ? null : () async {
                  final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                    title: const Text('Eliminare profilo?'),
                    content: Text('Vuoi eliminare “${profile['name']}”?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Elimina')),
                    ],
                  ));
                  if (confirm == true) {
                    setState(() {
                      profiles.removeWhere((p) => p['id'] == profile['id']);
                      if (activeProfileId == profile['id']) {
                        final fallback = profiles.first;
                        activeProfileId = fallback['id'] as String;
                        favorites = List<String>.from(fallback['favorites'] as List? ?? []);
                        background = Color(fallback['background'] as int? ?? const Color(0xFF101216).toARGB32());
                      }
                    });
                    await _saveProfiles();
                    refresh(() {});
                  }
                }, icon: const Icon(Icons.delete_outline)),
              ]),
              onTap: () => _switchProfile(profile, dialogContext),
            )),
            const Divider(),
            TextField(controller: nameController, maxLength: 18,
              decoration: const InputDecoration(labelText: 'Nome nuovo profilo', hintText: 'Es. Bambini')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: newAvatar,
              decoration: const InputDecoration(labelText: 'Avatar'),
              items: ['👤', '👨', '👩', '🧒', '👧', '🧑']
                  .map((avatar) => DropdownMenuItem(value: avatar, child: Text(avatar, style: const TextStyle(fontSize: 22))))
                  .toList(),
              onChanged: (value) { if (value != null) refresh(() => newAvatar = value); },
            ),
            TextField(controller: pinController, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
              decoration: const InputDecoration(labelText: 'PIN facoltativo (4–6 cifre)')),
          ]))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi')),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final pin = pinController.text.trim();
                if (name.isEmpty || profiles.length >= 6 ||
                    (pin.isNotEmpty && !RegExp(r'^\\d{4,6}$').hasMatch(pin))) return;
                final id = DateTime.now().microsecondsSinceEpoch.toString();
                setState(() {
                  final profile = <String, dynamic>{
                    'id': id, 'name': name, 'avatar': newAvatar,
                    'favorites': <String>[], 'background': const Color(0xFF101216).toARGB32(),
                  };
                  if (pin.isNotEmpty) profile['pinHash'] = _pinHash(pin);
                  profiles.add(profile);
                  activeProfileId = id;
                  favorites = [];
                  background = const Color(0xFF101216);
                  selected = 0;
                });
                await _saveProfiles();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Crea profilo'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    pinController.dispose();
  }

  Future<void> _loadApps() async {
    try {
      final raw = await _nativeApps.invokeMethod<List<dynamic>>('getApps');
      if (raw == null || !mounted) return;
      final found = raw.map((e) => TvApp(e['name'] as String, e['packageName'] as String, e['icon'] as String?)).toList();
      setState(() {
        installedApps = found;
        if (favorites.isEmpty) {
          favorites = _fallback.map((a) => a.packageName).where((p) => found.any((a) => a.packageName == p)).take(5).toList();
          if (favorites.isEmpty) favorites = found.take(5).map((a) => a.packageName).toList();
        } else {
          favorites = favorites.where((p) => found.any((a) => a.packageName == p)).take(5).toList();
        }
        if (selected >= found.length) selected = 0;
      });
      _saveFavorites();
    } on PlatformException {
      // Preview mode: keep the sample app tiles when native discovery is unavailable.
    }
  }

  Future<void> _launch(TvApp app) async {
    try { await _nativeApps.invokeMethod('launchApp', {'packageName': app.packageName}); }
    on PlatformException { }
  }

  void _key(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final k = event.logicalKey;
    var action = -1;
    setState(() {
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (menu >= 0) menu = -1; else menu = 0;
      } else if (k == LogicalKeyboardKey.arrowRight) {
        if (menu >= 0) menu = -1;
        else if (installedApps.isNotEmpty) selected = (selected + 1) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowDown) {
        if (menu >= 0) menu = (menu + 1) % 5;
        else if (installedApps.isNotEmpty) selected = (selected + 5) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowUp) {
        if (menu >= 0) menu = (menu + 4) % 5;
        else if (installedApps.isNotEmpty) selected = (selected - 5 + installedApps.length) % installedApps.length;
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
        if (page == 1) { page = 0; previewBackground = null; } else menu = -1;
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.select) {
        if (menu >= 0) {
          action = menu;
          if (menu == 0 || menu == 1) page = 0;
          if (menu == 4) { page = 1; previewBackground = null; }
          menu = -1;
        } else if (installedApps.isNotEmpty) {
          action = 5;
        }
      }
    });
    if (action == 2) _showAppSearch();
    if (action == 3) _showFavorites();
    if (action == 5 && installedApps.isNotEmpty) _launch(installedApps[selected]);
  }

  List<TvApp> get favoriteApps => favorites.map((p) => installedApps.where((a) => a.packageName == p).firstOrNull).whereType<TvApp>().toList();
  Future<void> _showAppSearch() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final query = controller.text.trim().toLowerCase();
          final matches = installedApps.where((app) => app.name.toLowerCase().contains(query)).take(8).toList();
          return AlertDialog(
            backgroundColor: const Color(0xFF202630),
            title: const Text('Cerca applicazioni'),
            content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => refresh(() {}),
                decoration: const InputDecoration(
                  hintText: 'Scrivi il nome di un’app',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 12),
              if (matches.isEmpty) const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)),
              ),
              for (final app in matches)
                ListTile(
                  dense: true,
                  leading: app.icon == null ? const Icon(Icons.apps) :
                    Image.memory(base64Decode(app.icon!), width: 32, height: 32),
                  title: Text(app.name),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _launch(app);
                  },
                ),
            ])),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi'))],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _showFavorites() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: const Text('Gestisci preferiti'),
        content: SizedBox(width: 420, child: ListView(
          shrinkWrap: true,
          children: installedApps.map((app) {
            final chosen = favorites.contains(app.packageName);
            return CheckboxListTile(
              value: chosen,
              title: Text(app.name),
              secondary: app.icon == null ? const Icon(Icons.apps) :
                Image.memory(base64Decode(app.icon!), width: 30, height: 30),
              onChanged: (value) {
                setState(() {
                  if (value == true && favorites.length < 5) {
                    favorites.add(app.packageName);
                  } else if (value == false) {
                    favorites.remove(app.packageName);
                  }
                });
                _saveFavorites();
                Navigator.pop(dialogContext);
                _showFavorites();
              },
            );
          }).toList(),
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fine'))],
      ),
    );
  }



  @override Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return KeyboardListener(
      focusNode: focus, onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: previewBackground ?? background,
        body: SafeArea(child: Stack(children: [
          Positioned.fill(child: Padding(
            padding: EdgeInsets.fromLTRB(size.width * .055, 26, size.width * .055, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('MyTV', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w300, letterSpacing: 2.4)),
                const SizedBox(width: 7), Container(width: 25, height: 2, color: _gold),
                const Spacer(), Text(clock, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, letterSpacing: 1.4)),
                const SizedBox(width: 18),
                GestureDetector(
                  onTap: _showProfiles,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CircleAvatar(radius: 17, backgroundColor: const Color(0xFF343A43),
                      child: Text(profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                        style: const TextStyle(fontSize: 17))),
                    const SizedBox(width: 7),
                    Text(activeProfileName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ),
              ]),
              const SizedBox(height: 36),
              const Text('I tuoi preferiti', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 15),
              SizedBox(height: size.height * .19, child: favoriteApps.isEmpty
                ? const Align(alignment: Alignment.centerLeft, child: Text('Le app preferite appariranno qui', style: TextStyle(color: Colors.white38)))
                : ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: true,
                    itemCount: favoriteApps.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = favorites.removeAt(oldIndex);
                        favorites.insert(newIndex, item);
                      });
                      _saveFavorites();
                    },
                    itemBuilder: (context, index) {
                      final app = favoriteApps[index];
                      return SizedBox(
                        key: ValueKey(app.packageName),
                        width: size.width * .165,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _AppTile(app: app, active: installedApps.indexOf(app) == selected, large: true,
                            onTap: () { setState(() => selected = installedApps.indexOf(app)); _launch(app); }),
                        ),
                      );
                    },
                  )),
              const SizedBox(height: 31),
              const Text('Applicazioni', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 17),
              Expanded(child: installedApps.isEmpty
                ? const Center(child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)))
                : GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, childAspectRatio: 1.5, crossAxisSpacing: 18, mainAxisSpacing: 18),
                  itemCount: installedApps.length,
                  itemBuilder: (context, i) => _AppTile(app: installedApps[i], active: selected == i,
                    onTap: () { setState(() => selected = i); _launch(installedApps[i]); }),
                )),
            ]),
          )),
          if (menu >= 0) Positioned.fill(child: GestureDetector(
            onTap: () => setState(() => menu = -1),
            child: Container(color: Colors.black.withValues(alpha: .42)),
          )),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            left: menu >= 0 ? 0 : -276,
            top: 0, bottom: 0, width: 276,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xF01A1F27),
                border: Border(right: BorderSide(color: _gold.withValues(alpha: .22))),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 28, offset: Offset(8, 0))],
              ),
              padding: const EdgeInsets.fromLTRB(20, 30, 16, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _showProfiles,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .055),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: .09)),
                    ),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: const Color(0xFF414A56),
                        child: Text(
                          profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                          style: const TextStyle(fontSize: 21),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(activeProfileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 3),
                        const Text('Profilo attivo  ·  Cambia', style: TextStyle(fontSize: 10, color: Colors.white54)),
                      ])),
                      const Icon(Icons.expand_more, color: Colors.white54, size: 18),
                    ]),
                  ),
                ),
                const SizedBox(height: 34),
                const Padding(
                  padding: EdgeInsets.only(left: 12, bottom: 12),
                  child: Text('MENU', style: TextStyle(fontSize: 10, letterSpacing: 2, color: Colors.white38, fontWeight: FontWeight.w600)),
                ),
                for (final item in const [
                  (Icons.home_rounded, 'Home'),
                  (Icons.apps_rounded, 'Applicazioni'),
                  (Icons.search_rounded, 'Cerca'),
                  (Icons.star_rounded, 'Preferiti'),
                  (Icons.tune_rounded, 'Impostazioni'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            menu = -1;
                            if (item.$2 == 'Impostazioni') { page = 1; previewBackground = null; }
                            if (item.$2 == 'Home' || item.$2 == 'Applicazioni') page = 0;
                          });
                          if (item.$2 == 'Cerca') _showAppSearch();
                          if (item.$2 == 'Preferiti') _showFavorites();
                        },
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: BoxDecoration(
                            color: (item.$2 == 'Impostazioni' && page == 1) ||
                                (item.$2 != 'Impostazioni' && item.$2 != 'Cerca' && item.$2 != 'Preferiti' && page == 0 && item.$2 == 'Home')
                              ? _gold.withValues(alpha: .13) : Colors.white.withValues(alpha: .025),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: (item.$2 == 'Impostazioni' && page == 1) ? _gold.withValues(alpha: .35) : Colors.white.withValues(alpha: .055)),
                          ),
                          child: Row(children: [
                            Icon(item.$1, size: 20,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white70),
                            const SizedBox(width: 14),
                            Text(item.$2, style: TextStyle(fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white.withValues(alpha: .9))),
                            const Spacer(),
                            if (item.$2 == 'Impostazioni' && page == 1)
                              const Icon(Icons.circle, size: 6, color: _gold),
                          ]),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Container(height: 1, color: Colors.white.withValues(alpha: .08)),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: Text('MyTV OS 2026', style: TextStyle(fontSize: 11, color: Colors.white38, letterSpacing: .7)),
                ),
              ]),
            )),
          if (page == 1) Positioned.fill(child: Container(
            color: previewBackground ?? background,
            padding: const EdgeInsets.all(40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('Impostazioni', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
                const Spacer(),
                IconButton(onPressed: () => setState(() { previewBackground = null; page = 0; }), icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 8),
              Text('Profilo: $activeProfileName', style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 28),
              const Text('Aspetto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('Scegli uno sfondo e guarda l’anteprima prima di salvarlo.', style: TextStyle(color: Colors.white60)),
              const SizedBox(height: 18),
              Wrap(spacing: 14, runSpacing: 14, children: [
                for (final c in const [
                  Color(0xFF101216), Color(0xFF123B42), Color(0xFF33254B),
                  Color(0xFF45484D), Color(0xFF7A6546), Color(0xFFE8E7E2),
                  Color(0xFF18304A), Color(0xFF4A2636), Color(0xFF263B2F),
                  Color(0xFFB7C5CC), Color(0xFF202A38), Color(0xFFD8C9AD),
                ])
                  GestureDetector(
                    onTap: () => setState(() => previewBackground = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 58, height: 58,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (previewBackground ?? background).toARGB32() == c.toARGB32() ? _gold : Colors.white38,
                          width: (previewBackground ?? background).toARGB32() == c.toARGB32() ? 2.5 : 1,
                        ),
                      ),
                      child: (previewBackground ?? background).toARGB32() == c.toARGB32()
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                    ),
                  ),
              ]),
              const Spacer(),
              const Text('Le applicazioni installate vengono rilevate automaticamente.', style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 16),
              Wrap(spacing: 12, children: [
                OutlinedButton(
                  onPressed: () => setState(() => previewBackground = null),
                  child: const Text('Annulla anteprima'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Ripristinare lo sfondo?'),
                        content: const Text('Lo sfondo di questo profilo tornerà al colore predefinito.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ripristina')),
                        ],
                      ),
                    );
                    if (confirm == true && mounted) {
                      setState(() {
                        background = const Color(0xFF101216);
                        previewBackground = null;
                      });
                      await _saveBackground();
                    }
                  },
                  child: const Text('Ripristina'),
                ),
                FilledButton(
                  onPressed: () async {
                    setState(() {
                      if (previewBackground != null) background = previewBackground!;
                      previewBackground = null;
                      page = 0;
                    });
                    await _saveBackground();
                  },
                  child: const Text('Salva sfondo'),
                ),
              ]),
            ]),
          )),
        ])),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  final TvApp app; final bool active; final bool large; final VoidCallback onTap;
  const _AppTile({required this.app, required this.active, required this.onTap, this.large = false});
  Color _colorFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube')) return const Color(0xFFFF3333);
    if (n.contains('netflix')) return const Color(0xFFE50914);
    if (n.contains('prime')) return const Color(0xFF36A9E8);
    if (n.contains('disney')) return const Color(0xFF6D8BFF);
    if (n.contains('spotify')) return const Color(0xFF1DB954);
    return const Color(0xFFD7DCE4);
  }
  IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube') || n.contains('video')) return Icons.play_circle_outline;
    if (n.contains('netflix') || n.contains('movie')) return Icons.movie_outlined;
    if (n.contains('music') || n.contains('spotify')) return Icons.music_note_rounded;
    if (n.contains('settings')) return Icons.settings_rounded;
    if (n.contains('browser') || n.contains('internet') || n.contains('chrome')) return Icons.language_rounded;
    return Icons.apps_rounded;
  }
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 180), curve: Curves.easeOut,
      transform: Matrix4.identity()..scale(active ? 1.055 : 1.0),
      decoration: BoxDecoration(
        color: active ? Colors.white.withValues(alpha: .14) : _glass,
        borderRadius: BorderRadius.circular(large ? 21 : 17),
        border: Border.all(color: active ? _gold.withValues(alpha: .85) : Colors.white.withValues(alpha: .10), width: active ? 1.4 : 1),
        boxShadow: active ? [BoxShadow(color: _gold.withValues(alpha: .13), blurRadius: 22, spreadRadius: 1)] : const [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active) Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
            child: Text(
              app.name,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          if (app.icon != null && app.icon!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(large ? 15 : 12),
              child: Image.memory(
                base64Decode(app.icon!),
                width: active ? (large ? 62 : 46) : (large ? 76 : 58),
                height: active ? (large ? 62 : 46) : (large ? 76 : 58),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
              ),
            )
          else
            Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
        ],
      ),
    ),
  );
}
).hasMatch(value)) {
              profile['pinHash'] = _pinHash(value);
            } else {
              return;
            }
            await _saveProfiles();
            refresh(() {});
            if (ctx.mounted) Navigator.pop(ctx);
          }, child: const Text('Salva')),
        ],
      )),
    );
    name.dispose();
    pin.dispose();
  }

  Future<void> _showProfiles() async {
    final nameController = TextEditingController();
    final pinController = TextEditingController();
    String newAvatar = '👤';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          backgroundColor: const Color(0xFF202630),
          title: const Text('Profili'),
          content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...profiles.map((profile) => ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.white12,
                child: Text(profile['avatar'] as String? ?? '👤', style: const TextStyle(fontSize: 20)),
              ),
              title: Text(profile['name'] as String? ?? 'Profilo'),
              subtitle: Text(profile['pinHash'] == null ? 'Senza PIN' : 'Protetto da PIN'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Modifica', onPressed: () => _editProfile(profile, refresh), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: 'Elimina', onPressed: profiles.length <= 1 ? null : () async {
                  final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                    title: const Text('Eliminare profilo?'),
                    content: Text('Vuoi eliminare “${profile['name']}”?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Elimina')),
                    ],
                  ));
                  if (confirm == true) {
                    setState(() {
                      profiles.removeWhere((p) => p['id'] == profile['id']);
                      if (activeProfileId == profile['id']) {
                        final fallback = profiles.first;
                        activeProfileId = fallback['id'] as String;
                        favorites = List<String>.from(fallback['favorites'] as List? ?? []);
                        background = Color(fallback['background'] as int? ?? const Color(0xFF101216).toARGB32());
                      }
                    });
                    await _saveProfiles();
                    refresh(() {});
                  }
                }, icon: const Icon(Icons.delete_outline)),
              ]),
              onTap: () => _switchProfile(profile, dialogContext),
            )),
            const Divider(),
            TextField(controller: nameController, maxLength: 18,
              decoration: const InputDecoration(labelText: 'Nome nuovo profilo', hintText: 'Es. Bambini')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: newAvatar,
              decoration: const InputDecoration(labelText: 'Avatar'),
              items: ['👤', '👨', '👩', '🧒', '👧', '🧑']
                  .map((avatar) => DropdownMenuItem(value: avatar, child: Text(avatar, style: const TextStyle(fontSize: 22))))
                  .toList(),
              onChanged: (value) { if (value != null) refresh(() => newAvatar = value); },
            ),
            TextField(controller: pinController, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
              decoration: const InputDecoration(labelText: 'PIN facoltativo (4–6 cifre)')),
          ]))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi')),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final pin = pinController.text.trim();
                if (name.isEmpty || profiles.length >= 6 ||
                    (pin.isNotEmpty && !RegExp(r'^\d{4,6}).hasMatch(pin))) return;
                final id = DateTime.now().microsecondsSinceEpoch.toString();
                setState(() {
                  final profile = <String, dynamic>{
                    'id': id, 'name': name, 'avatar': newAvatar,
                    'favorites': <String>[], 'background': const Color(0xFF101216).toARGB32(),
                  };
                  if (pin.isNotEmpty) profile['pinHash'] = _pinHash(pin);
                  profiles.add(profile);
                  activeProfileId = id;
                  favorites = [];
                  background = const Color(0xFF101216);
                  selected = 0;
                });
                await _saveProfiles();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Crea profilo'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    pinController.dispose();
  }

  Future<void> _loadApps() async {
    try {
      final raw = await _nativeApps.invokeMethod<List<dynamic>>('getApps');
      if (raw == null || !mounted) return;
      final found = raw.map((e) => TvApp(e['name'] as String, e['packageName'] as String, e['icon'] as String?)).toList();
      setState(() {
        installedApps = found;
        if (favorites.isEmpty) {
          favorites = _fallback.map((a) => a.packageName).where((p) => found.any((a) => a.packageName == p)).take(5).toList();
          if (favorites.isEmpty) favorites = found.take(5).map((a) => a.packageName).toList();
        } else {
          favorites = favorites.where((p) => found.any((a) => a.packageName == p)).take(5).toList();
        }
        if (selected >= found.length) selected = 0;
      });
      _saveFavorites();
    } on PlatformException {
      // Preview mode: keep the sample app tiles when native discovery is unavailable.
    }
  }

  Future<void> _launch(TvApp app) async {
    try { await _nativeApps.invokeMethod('launchApp', {'packageName': app.packageName}); }
    on PlatformException { }
  }

  void _key(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final k = event.logicalKey;
    var action = -1;
    setState(() {
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (menu >= 0) menu = -1; else menu = 0;
      } else if (k == LogicalKeyboardKey.arrowRight) {
        if (menu >= 0) menu = -1;
        else if (installedApps.isNotEmpty) selected = (selected + 1) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowDown) {
        if (menu >= 0) menu = (menu + 1) % 5;
        else if (installedApps.isNotEmpty) selected = (selected + 5) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowUp) {
        if (menu >= 0) menu = (menu + 4) % 5;
        else if (installedApps.isNotEmpty) selected = (selected - 5 + installedApps.length) % installedApps.length;
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
        if (page == 1) { page = 0; previewBackground = null; } else menu = -1;
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.select) {
        if (menu >= 0) {
          action = menu;
          if (menu == 0 || menu == 1) page = 0;
          if (menu == 4) { page = 1; previewBackground = null; }
          menu = -1;
        } else if (installedApps.isNotEmpty) {
          action = 5;
        }
      }
    });
    if (action == 2) _showAppSearch();
    if (action == 3) _showFavorites();
    if (action == 5 && installedApps.isNotEmpty) _launch(installedApps[selected]);
  }

  List<TvApp> get favoriteApps => favorites.map((p) => installedApps.where((a) => a.packageName == p).firstOrNull).whereType<TvApp>().toList();
  Future<void> _showAppSearch() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final query = controller.text.trim().toLowerCase();
          final matches = installedApps.where((app) => app.name.toLowerCase().contains(query)).take(8).toList();
          return AlertDialog(
            backgroundColor: const Color(0xFF202630),
            title: const Text('Cerca applicazioni'),
            content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => refresh(() {}),
                decoration: const InputDecoration(
                  hintText: 'Scrivi il nome di un’app',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 12),
              if (matches.isEmpty) const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)),
              ),
              for (final app in matches)
                ListTile(
                  dense: true,
                  leading: app.icon == null ? const Icon(Icons.apps) :
                    Image.memory(base64Decode(app.icon!), width: 32, height: 32),
                  title: Text(app.name),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _launch(app);
                  },
                ),
            ])),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi'))],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _showFavorites() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: const Text('Gestisci preferiti'),
        content: SizedBox(width: 420, child: ListView(
          shrinkWrap: true,
          children: installedApps.map((app) {
            final chosen = favorites.contains(app.packageName);
            return CheckboxListTile(
              value: chosen,
              title: Text(app.name),
              secondary: app.icon == null ? const Icon(Icons.apps) :
                Image.memory(base64Decode(app.icon!), width: 30, height: 30),
              onChanged: (value) {
                setState(() {
                  if (value == true && favorites.length < 5) {
                    favorites.add(app.packageName);
                  } else if (value == false) {
                    favorites.remove(app.packageName);
                  }
                });
                _saveFavorites();
                Navigator.pop(dialogContext);
                _showFavorites();
              },
            );
          }).toList(),
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fine'))],
      ),
    );
  }



  @override Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return KeyboardListener(
      focusNode: focus, onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: previewBackground ?? background,
        body: SafeArea(child: Stack(children: [
          Positioned.fill(child: Padding(
            padding: EdgeInsets.fromLTRB(size.width * .055, 26, size.width * .055, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('MyTV', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w300, letterSpacing: 2.4)),
                const SizedBox(width: 7), Container(width: 25, height: 2, color: _gold),
                const Spacer(), Text(clock, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, letterSpacing: 1.4)),
                const SizedBox(width: 18),
                GestureDetector(
                  onTap: _showProfiles,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CircleAvatar(radius: 17, backgroundColor: const Color(0xFF343A43),
                      child: Text(profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                        style: const TextStyle(fontSize: 17))),
                    const SizedBox(width: 7),
                    Text(activeProfileName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ),
              ]),
              const SizedBox(height: 36),
              const Text('I tuoi preferiti', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 15),
              SizedBox(height: size.height * .19, child: favoriteApps.isEmpty
                ? const Align(alignment: Alignment.centerLeft, child: Text('Le app preferite appariranno qui', style: TextStyle(color: Colors.white38)))
                : ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: true,
                    itemCount: favoriteApps.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = favorites.removeAt(oldIndex);
                        favorites.insert(newIndex, item);
                      });
                      _saveFavorites();
                    },
                    itemBuilder: (context, index) {
                      final app = favoriteApps[index];
                      return SizedBox(
                        key: ValueKey(app.packageName),
                        width: size.width * .165,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _AppTile(app: app, active: installedApps.indexOf(app) == selected, large: true,
                            onTap: () { setState(() => selected = installedApps.indexOf(app)); _launch(app); }),
                        ),
                      );
                    },
                  )),
              const SizedBox(height: 31),
              const Text('Applicazioni', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 17),
              Expanded(child: installedApps.isEmpty
                ? const Center(child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)))
                : GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, childAspectRatio: 1.5, crossAxisSpacing: 18, mainAxisSpacing: 18),
                  itemCount: installedApps.length,
                  itemBuilder: (context, i) => _AppTile(app: installedApps[i], active: selected == i,
                    onTap: () { setState(() => selected = i); _launch(installedApps[i]); }),
                )),
            ]),
          )),
          if (menu >= 0) Positioned.fill(child: GestureDetector(
            onTap: () => setState(() => menu = -1),
            child: Container(color: Colors.black.withValues(alpha: .42)),
          )),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            left: menu >= 0 ? 0 : -276,
            top: 0, bottom: 0, width: 276,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xF01A1F27),
                border: Border(right: BorderSide(color: _gold.withValues(alpha: .22))),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 28, offset: Offset(8, 0))],
              ),
              padding: const EdgeInsets.fromLTRB(20, 30, 16, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _showProfiles,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .055),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: .09)),
                    ),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: const Color(0xFF414A56),
                        child: Text(
                          profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                          style: const TextStyle(fontSize: 21),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(activeProfileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 3),
                        const Text('Profilo attivo  ·  Cambia', style: TextStyle(fontSize: 10, color: Colors.white54)),
                      ])),
                      const Icon(Icons.expand_more, color: Colors.white54, size: 18),
                    ]),
                  ),
                ),
                const SizedBox(height: 34),
                const Padding(
                  padding: EdgeInsets.only(left: 12, bottom: 12),
                  child: Text('MENU', style: TextStyle(fontSize: 10, letterSpacing: 2, color: Colors.white38, fontWeight: FontWeight.w600)),
                ),
                for (final item in const [
                  (Icons.home_rounded, 'Home'),
                  (Icons.apps_rounded, 'Applicazioni'),
                  (Icons.search_rounded, 'Cerca'),
                  (Icons.star_rounded, 'Preferiti'),
                  (Icons.tune_rounded, 'Impostazioni'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            menu = -1;
                            if (item.$2 == 'Impostazioni') { page = 1; previewBackground = null; }
                            if (item.$2 == 'Home' || item.$2 == 'Applicazioni') page = 0;
                          });
                          if (item.$2 == 'Cerca') _showAppSearch();
                          if (item.$2 == 'Preferiti') _showFavorites();
                        },
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: BoxDecoration(
                            color: (item.$2 == 'Impostazioni' && page == 1) ||
                                (item.$2 != 'Impostazioni' && item.$2 != 'Cerca' && item.$2 != 'Preferiti' && page == 0 && item.$2 == 'Home')
                              ? _gold.withValues(alpha: .13) : Colors.white.withValues(alpha: .025),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: (item.$2 == 'Impostazioni' && page == 1) ? _gold.withValues(alpha: .35) : Colors.white.withValues(alpha: .055)),
                          ),
                          child: Row(children: [
                            Icon(item.$1, size: 20,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white70),
                            const SizedBox(width: 14),
                            Text(item.$2, style: TextStyle(fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white.withValues(alpha: .9))),
                            const Spacer(),
                            if (item.$2 == 'Impostazioni' && page == 1)
                              const Icon(Icons.circle, size: 6, color: _gold),
                          ]),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Container(height: 1, color: Colors.white.withValues(alpha: .08)),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: Text('MyTV OS 2026', style: TextStyle(fontSize: 11, color: Colors.white38, letterSpacing: .7)),
                ),
              ]),
            )),
          if (page == 1) Positioned.fill(child: Container(
            color: previewBackground ?? background,
            padding: const EdgeInsets.all(40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('Impostazioni', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
                const Spacer(),
                IconButton(onPressed: () => setState(() { previewBackground = null; page = 0; }), icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 8),
              Text('Profilo: $activeProfileName', style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 28),
              const Text('Aspetto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('Scegli uno sfondo e guarda l’anteprima prima di salvarlo.', style: TextStyle(color: Colors.white60)),
              const SizedBox(height: 18),
              Wrap(spacing: 14, runSpacing: 14, children: [
                for (final c in const [
                  Color(0xFF101216), Color(0xFF123B42), Color(0xFF33254B),
                  Color(0xFF45484D), Color(0xFF7A6546), Color(0xFFE8E7E2),
                  Color(0xFF18304A), Color(0xFF4A2636), Color(0xFF263B2F),
                  Color(0xFFB7C5CC), Color(0xFF202A38), Color(0xFFD8C9AD),
                ])
                  GestureDetector(
                    onTap: () => setState(() => previewBackground = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 58, height: 58,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (previewBackground ?? background).toARGB32() == c.toARGB32() ? _gold : Colors.white38,
                          width: (previewBackground ?? background).toARGB32() == c.toARGB32() ? 2.5 : 1,
                        ),
                      ),
                      child: (previewBackground ?? background).toARGB32() == c.toARGB32()
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                    ),
                  ),
              ]),
              const Spacer(),
              const Text('Le applicazioni installate vengono rilevate automaticamente.', style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 16),
              Wrap(spacing: 12, children: [
                OutlinedButton(
                  onPressed: () => setState(() => previewBackground = null),
                  child: const Text('Annulla anteprima'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Ripristinare lo sfondo?'),
                        content: const Text('Lo sfondo di questo profilo tornerà al colore predefinito.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ripristina')),
                        ],
                      ),
                    );
                    if (confirm == true && mounted) {
                      setState(() {
                        background = const Color(0xFF101216);
                        previewBackground = null;
                      });
                      await _saveBackground();
                    }
                  },
                  child: const Text('Ripristina'),
                ),
                FilledButton(
                  onPressed: () async {
                    setState(() {
                      if (previewBackground != null) background = previewBackground!;
                      previewBackground = null;
                      page = 0;
                    });
                    await _saveBackground();
                  },
                  child: const Text('Salva sfondo'),
                ),
              ]),
            ]),
          )),
        ])),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  final TvApp app; final bool active; final bool large; final VoidCallback onTap;
  const _AppTile({required this.app, required this.active, required this.onTap, this.large = false});
  Color _colorFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube')) return const Color(0xFFFF3333);
    if (n.contains('netflix')) return const Color(0xFFE50914);
    if (n.contains('prime')) return const Color(0xFF36A9E8);
    if (n.contains('disney')) return const Color(0xFF6D8BFF);
    if (n.contains('spotify')) return const Color(0xFF1DB954);
    return const Color(0xFFD7DCE4);
  }
  IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube') || n.contains('video')) return Icons.play_circle_outline;
    if (n.contains('netflix') || n.contains('movie')) return Icons.movie_outlined;
    if (n.contains('music') || n.contains('spotify')) return Icons.music_note_rounded;
    if (n.contains('settings')) return Icons.settings_rounded;
    if (n.contains('browser') || n.contains('internet') || n.contains('chrome')) return Icons.language_rounded;
    return Icons.apps_rounded;
  }
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 180), curve: Curves.easeOut,
      transform: Matrix4.identity()..scale(active ? 1.055 : 1.0),
      decoration: BoxDecoration(
        color: active ? Colors.white.withValues(alpha: .14) : _glass,
        borderRadius: BorderRadius.circular(large ? 21 : 17),
        border: Border.all(color: active ? _gold.withValues(alpha: .85) : Colors.white.withValues(alpha: .10), width: active ? 1.4 : 1),
        boxShadow: active ? [BoxShadow(color: _gold.withValues(alpha: .13), blurRadius: 22, spreadRadius: 1)] : const [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active) Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
            child: Text(
              app.name,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          if (app.icon != null && app.icon!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(large ? 15 : 12),
              child: Image.memory(
                base64Decode(app.icon!),
                width: active ? (large ? 62 : 46) : (large ? 76 : 58),
                height: active ? (large ? 62 : 46) : (large ? 76 : 58),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
              ),
            )
          else
            Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
        ],
      ),
    ),
  );
}
).hasMatch(pin))) return;
                final id = DateTime.now().microsecondsSinceEpoch.toString();
                setState(() {
                  final profile = <String, dynamic>{
                    'id': id, 'name': name, 'avatar': newAvatar,
                    'favorites': <String>[], 'background': const Color(0xFF101216).toARGB32(),
                  };
                  if (pin.isNotEmpty) profile['pinHash'] = _pinHash(pin);
                  profiles.add(profile);
                  activeProfileId = id;
                  favorites = [];
                  background = const Color(0xFF101216);
                  selected = 0;
                });
                await _saveProfiles();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Crea profilo'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    pinController.dispose();
  }

  Future<void> _loadApps() async {
    try {
      final raw = await _nativeApps.invokeMethod<List<dynamic>>('getApps');
      if (raw == null || !mounted) return;
      final found = raw.map((e) => TvApp(e['name'] as String, e['packageName'] as String, e['icon'] as String?)).toList();
      setState(() {
        installedApps = found;
        if (favorites.isEmpty) {
          favorites = _fallback.map((a) => a.packageName).where((p) => found.any((a) => a.packageName == p)).take(5).toList();
          if (favorites.isEmpty) favorites = found.take(5).map((a) => a.packageName).toList();
        } else {
          favorites = favorites.where((p) => found.any((a) => a.packageName == p)).take(5).toList();
        }
        if (selected >= found.length) selected = 0;
      });
      _saveFavorites();
    } on PlatformException {
      // Preview mode: keep the sample app tiles when native discovery is unavailable.
    }
  }

  Future<void> _launch(TvApp app) async {
    try { await _nativeApps.invokeMethod('launchApp', {'packageName': app.packageName}); }
    on PlatformException { }
  }

  void _key(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final k = event.logicalKey;
    var action = -1;
    setState(() {
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (menu >= 0) menu = -1; else menu = 0;
      } else if (k == LogicalKeyboardKey.arrowRight) {
        if (menu >= 0) menu = -1;
        else if (installedApps.isNotEmpty) selected = (selected + 1) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowDown) {
        if (menu >= 0) menu = (menu + 1) % 5;
        else if (installedApps.isNotEmpty) selected = (selected + 5) % installedApps.length;
      } else if (k == LogicalKeyboardKey.arrowUp) {
        if (menu >= 0) menu = (menu + 4) % 5;
        else if (installedApps.isNotEmpty) selected = (selected - 5 + installedApps.length) % installedApps.length;
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
        if (page == 1) { page = 0; previewBackground = null; } else menu = -1;
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.select) {
        if (menu >= 0) {
          action = menu;
          if (menu == 0 || menu == 1) page = 0;
          if (menu == 4) { page = 1; previewBackground = null; }
          menu = -1;
        } else if (installedApps.isNotEmpty) {
          action = 5;
        }
      }
    });
    if (action == 2) _showAppSearch();
    if (action == 3) _showFavorites();
    if (action == 5 && installedApps.isNotEmpty) _launch(installedApps[selected]);
  }

  List<TvApp> get favoriteApps => favorites.map((p) => installedApps.where((a) => a.packageName == p).firstOrNull).whereType<TvApp>().toList();
  Future<void> _showAppSearch() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final query = controller.text.trim().toLowerCase();
          final matches = installedApps.where((app) => app.name.toLowerCase().contains(query)).take(8).toList();
          return AlertDialog(
            backgroundColor: const Color(0xFF202630),
            title: const Text('Cerca applicazioni'),
            content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => refresh(() {}),
                decoration: const InputDecoration(
                  hintText: 'Scrivi il nome di un’app',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 12),
              if (matches.isEmpty) const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)),
              ),
              for (final app in matches)
                ListTile(
                  dense: true,
                  leading: app.icon == null ? const Icon(Icons.apps) :
                    Image.memory(base64Decode(app.icon!), width: 32, height: 32),
                  title: Text(app.name),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _launch(app);
                  },
                ),
            ])),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi'))],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _showFavorites() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF202630),
        title: const Text('Gestisci preferiti'),
        content: SizedBox(width: 420, child: ListView(
          shrinkWrap: true,
          children: installedApps.map((app) {
            final chosen = favorites.contains(app.packageName);
            return CheckboxListTile(
              value: chosen,
              title: Text(app.name),
              secondary: app.icon == null ? const Icon(Icons.apps) :
                Image.memory(base64Decode(app.icon!), width: 30, height: 30),
              onChanged: (value) {
                setState(() {
                  if (value == true && favorites.length < 5) {
                    favorites.add(app.packageName);
                  } else if (value == false) {
                    favorites.remove(app.packageName);
                  }
                });
                _saveFavorites();
                Navigator.pop(dialogContext);
                _showFavorites();
              },
            );
          }).toList(),
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fine'))],
      ),
    );
  }



  @override Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return KeyboardListener(
      focusNode: focus, onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: previewBackground ?? background,
        body: SafeArea(child: Stack(children: [
          Positioned.fill(child: Padding(
            padding: EdgeInsets.fromLTRB(size.width * .055, 26, size.width * .055, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('MyTV', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w300, letterSpacing: 2.4)),
                const SizedBox(width: 7), Container(width: 25, height: 2, color: _gold),
                const Spacer(), Text(clock, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, letterSpacing: 1.4)),
                const SizedBox(width: 18),
                GestureDetector(
                  onTap: _showProfiles,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CircleAvatar(radius: 17, backgroundColor: const Color(0xFF343A43),
                      child: Text(profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                        style: const TextStyle(fontSize: 17))),
                    const SizedBox(width: 7),
                    Text(activeProfileName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ),
              ]),
              const SizedBox(height: 36),
              const Text('I tuoi preferiti', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 15),
              SizedBox(height: size.height * .19, child: favoriteApps.isEmpty
                ? const Align(alignment: Alignment.centerLeft, child: Text('Le app preferite appariranno qui', style: TextStyle(color: Colors.white38)))
                : ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: true,
                    itemCount: favoriteApps.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = favorites.removeAt(oldIndex);
                        favorites.insert(newIndex, item);
                      });
                      _saveFavorites();
                    },
                    itemBuilder: (context, index) {
                      final app = favoriteApps[index];
                      return SizedBox(
                        key: ValueKey(app.packageName),
                        width: size.width * .165,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _AppTile(app: app, active: installedApps.indexOf(app) == selected, large: true,
                            onTap: () { setState(() => selected = installedApps.indexOf(app)); _launch(app); }),
                        ),
                      );
                    },
                  )),
              const SizedBox(height: 31),
              const Text('Applicazioni', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 17),
              Expanded(child: installedApps.isEmpty
                ? const Center(child: Text('Nessuna applicazione trovata', style: TextStyle(color: Colors.white54)))
                : GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, childAspectRatio: 1.5, crossAxisSpacing: 18, mainAxisSpacing: 18),
                  itemCount: installedApps.length,
                  itemBuilder: (context, i) => _AppTile(app: installedApps[i], active: selected == i,
                    onTap: () { setState(() => selected = i); _launch(installedApps[i]); }),
                )),
            ]),
          )),
          if (menu >= 0) Positioned.fill(child: GestureDetector(
            onTap: () => setState(() => menu = -1),
            child: Container(color: Colors.black.withValues(alpha: .42)),
          )),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            left: menu >= 0 ? 0 : -276,
            top: 0, bottom: 0, width: 276,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xF01A1F27),
                border: Border(right: BorderSide(color: _gold.withValues(alpha: .22))),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 28, offset: Offset(8, 0))],
              ),
              padding: const EdgeInsets.fromLTRB(20, 30, 16, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _showProfiles,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .055),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: .09)),
                    ),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: const Color(0xFF414A56),
                        child: Text(
                          profiles.firstWhere((p) => p['id'] == activeProfileId, orElse: () => {'avatar': '👤'})['avatar'] as String,
                          style: const TextStyle(fontSize: 21),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(activeProfileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 3),
                        const Text('Profilo attivo  ·  Cambia', style: TextStyle(fontSize: 10, color: Colors.white54)),
                      ])),
                      const Icon(Icons.expand_more, color: Colors.white54, size: 18),
                    ]),
                  ),
                ),
                const SizedBox(height: 34),
                const Padding(
                  padding: EdgeInsets.only(left: 12, bottom: 12),
                  child: Text('MENU', style: TextStyle(fontSize: 10, letterSpacing: 2, color: Colors.white38, fontWeight: FontWeight.w600)),
                ),
                for (final item in const [
                  (Icons.home_rounded, 'Home'),
                  (Icons.apps_rounded, 'Applicazioni'),
                  (Icons.search_rounded, 'Cerca'),
                  (Icons.star_rounded, 'Preferiti'),
                  (Icons.tune_rounded, 'Impostazioni'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            menu = -1;
                            if (item.$2 == 'Impostazioni') { page = 1; previewBackground = null; }
                            if (item.$2 == 'Home' || item.$2 == 'Applicazioni') page = 0;
                          });
                          if (item.$2 == 'Cerca') _showAppSearch();
                          if (item.$2 == 'Preferiti') _showFavorites();
                        },
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: BoxDecoration(
                            color: (item.$2 == 'Impostazioni' && page == 1) ||
                                (item.$2 != 'Impostazioni' && item.$2 != 'Cerca' && item.$2 != 'Preferiti' && page == 0 && item.$2 == 'Home')
                              ? _gold.withValues(alpha: .13) : Colors.white.withValues(alpha: .025),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: (item.$2 == 'Impostazioni' && page == 1) ? _gold.withValues(alpha: .35) : Colors.white.withValues(alpha: .055)),
                          ),
                          child: Row(children: [
                            Icon(item.$1, size: 20,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white70),
                            const SizedBox(width: 14),
                            Text(item.$2, style: TextStyle(fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: (item.$2 == 'Impostazioni' && page == 1) ? _gold : Colors.white.withValues(alpha: .9))),
                            const Spacer(),
                            if (item.$2 == 'Impostazioni' && page == 1)
                              const Icon(Icons.circle, size: 6, color: _gold),
                          ]),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Container(height: 1, color: Colors.white.withValues(alpha: .08)),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: Text('MyTV OS 2026', style: TextStyle(fontSize: 11, color: Colors.white38, letterSpacing: .7)),
                ),
              ]),
            )),
          if (page == 1) Positioned.fill(child: Container(
            color: previewBackground ?? background,
            padding: const EdgeInsets.all(40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('Impostazioni', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
                const Spacer(),
                IconButton(onPressed: () => setState(() { previewBackground = null; page = 0; }), icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 8),
              Text('Profilo: $activeProfileName', style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 28),
              const Text('Aspetto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('Scegli uno sfondo e guarda l’anteprima prima di salvarlo.', style: TextStyle(color: Colors.white60)),
              const SizedBox(height: 18),
              Wrap(spacing: 14, runSpacing: 14, children: [
                for (final c in const [
                  Color(0xFF101216), Color(0xFF123B42), Color(0xFF33254B),
                  Color(0xFF45484D), Color(0xFF7A6546), Color(0xFFE8E7E2),
                  Color(0xFF18304A), Color(0xFF4A2636), Color(0xFF263B2F),
                  Color(0xFFB7C5CC), Color(0xFF202A38), Color(0xFFD8C9AD),
                ])
                  GestureDetector(
                    onTap: () => setState(() => previewBackground = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 58, height: 58,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (previewBackground ?? background).toARGB32() == c.toARGB32() ? _gold : Colors.white38,
                          width: (previewBackground ?? background).toARGB32() == c.toARGB32() ? 2.5 : 1,
                        ),
                      ),
                      child: (previewBackground ?? background).toARGB32() == c.toARGB32()
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                    ),
                  ),
              ]),
              const Spacer(),
              const Text('Le applicazioni installate vengono rilevate automaticamente.', style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 16),
              Wrap(spacing: 12, children: [
                OutlinedButton(
                  onPressed: () => setState(() => previewBackground = null),
                  child: const Text('Annulla anteprima'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Ripristinare lo sfondo?'),
                        content: const Text('Lo sfondo di questo profilo tornerà al colore predefinito.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ripristina')),
                        ],
                      ),
                    );
                    if (confirm == true && mounted) {
                      setState(() {
                        background = const Color(0xFF101216);
                        previewBackground = null;
                      });
                      await _saveBackground();
                    }
                  },
                  child: const Text('Ripristina'),
                ),
                FilledButton(
                  onPressed: () async {
                    setState(() {
                      if (previewBackground != null) background = previewBackground!;
                      previewBackground = null;
                      page = 0;
                    });
                    await _saveBackground();
                  },
                  child: const Text('Salva sfondo'),
                ),
              ]),
            ]),
          )),
        ])),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  final TvApp app; final bool active; final bool large; final VoidCallback onTap;
  const _AppTile({required this.app, required this.active, required this.onTap, this.large = false});
  Color _colorFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube')) return const Color(0xFFFF3333);
    if (n.contains('netflix')) return const Color(0xFFE50914);
    if (n.contains('prime')) return const Color(0xFF36A9E8);
    if (n.contains('disney')) return const Color(0xFF6D8BFF);
    if (n.contains('spotify')) return const Color(0xFF1DB954);
    return const Color(0xFFD7DCE4);
  }
  IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('youtube') || n.contains('video')) return Icons.play_circle_outline;
    if (n.contains('netflix') || n.contains('movie')) return Icons.movie_outlined;
    if (n.contains('music') || n.contains('spotify')) return Icons.music_note_rounded;
    if (n.contains('settings')) return Icons.settings_rounded;
    if (n.contains('browser') || n.contains('internet') || n.contains('chrome')) return Icons.language_rounded;
    return Icons.apps_rounded;
  }
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 180), curve: Curves.easeOut,
      transform: Matrix4.identity()..scale(active ? 1.055 : 1.0),
      decoration: BoxDecoration(
        color: active ? Colors.white.withValues(alpha: .14) : _glass,
        borderRadius: BorderRadius.circular(large ? 21 : 17),
        border: Border.all(color: active ? _gold.withValues(alpha: .85) : Colors.white.withValues(alpha: .10), width: active ? 1.4 : 1),
        boxShadow: active ? [BoxShadow(color: _gold.withValues(alpha: .13), blurRadius: 22, spreadRadius: 1)] : const [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active) Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
            child: Text(
              app.name,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          if (app.icon != null && app.icon!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(large ? 15 : 12),
              child: Image.memory(
                base64Decode(app.icon!),
                width: active ? (large ? 62 : 46) : (large ? 76 : 58),
                height: active ? (large ? 62 : 46) : (large ? 76 : 58),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
              ),
            )
          else
            Icon(_iconFor(app.name), size: active ? 34 : (large ? 42 : 34), color: _colorFor(app.name)),
        ],
      ),
    ),
  );
}
