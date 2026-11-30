import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MyTvOsApp());

const _gold = Color(0xFFD7B66D);
const _glass = Color(0x22FFFFFF);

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
    home: const HomeScreen(),
  );
}

class TvApp {
  final String name;
  final IconData icon;
  final Color color;
  const TvApp(this.name, this.icon, this.color);
}

const apps = <TvApp>[
  TvApp('YouTube', Icons.smart_display_rounded, Color(0xFFFF3333)),
  TvApp('Netflix', Icons.movie_creation_outlined, Color(0xFFE50914)),
  TvApp('Prime Video', Icons.play_circle_outline, Color(0xFF36A9E8)),
  TvApp('Disney+', Icons.auto_awesome, Color(0xFF6D8BFF)),
  TvApp('Spotify', Icons.music_note_rounded, Color(0xFF1DB954)),
  TvApp('Internet', Icons.language_rounded, Color(0xFF58B9C7)),
  TvApp('Impostazioni', Icons.settings_rounded, Color(0xFF9CA8B8)),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selected = 0;
  int menu = -1;
  int page = 0;
  Color background = const Color(0xFF101216);
  final favorites = <int>[0,1,2,3,4];
  final focus = FocusNode();

  @override void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus()); }
  @override void dispose() { focus.dispose(); super.dispose(); }

  void key(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final k = event.logicalKey;
    setState(() {
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (menu >= 0) { menu = -1; } else { menu = 0; }
      } else if (k == LogicalKeyboardKey.arrowRight) {
        if (menu >= 0) menu = -1; else selected = (selected + 1) % apps.length;
      } else if (k == LogicalKeyboardKey.arrowDown) {
        if (menu >= 0) menu = (menu + 1) % 5; else selected = (selected + 5) % apps.length;
      } else if (k == LogicalKeyboardKey.arrowUp) {
        if (menu >= 0) menu = (menu + 4) % 5; else selected = (selected - 5 + apps.length) % apps.length;
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
        menu = -1;
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.select) {
        if (menu >= 0 && menu == 4) page = 1;
      }
    });
  }

  @override Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return KeyboardListener(
      focusNode: focus, onKeyEvent: key,
      child: Scaffold(
        backgroundColor: background,
        body: SafeArea(child: Stack(children: [
          Positioned.fill(child: Padding(
            padding: EdgeInsets.fromLTRB(size.width * .055, 26, size.width * .055, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('MyTV', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w300, letterSpacing: 2.4)),
                const SizedBox(width: 7),
                Container(width: 25, height: 2, color: _gold),
                const Spacer(),
                Text(TimeOfDay.now().format(context), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, letterSpacing: 1.4)),
                const SizedBox(width: 18),
                const CircleAvatar(radius: 17, backgroundColor: Color(0xFF343A43), child: Icon(Icons.person_outline, size: 19)),
              ]),
              const SizedBox(height: 36),
              const Text('I tuoi preferiti', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 15),
              SizedBox(height: size.height * .19, child: Row(children: favorites.asMap().entries.map((entry) {
                final i = entry.value; final app = apps[i];
                return Expanded(child: Padding(padding: const EdgeInsets.only(right: 12), child: _AppTile(app: app, active: selected == i, large: true, onTap: () => setState(() => selected = i))));
              }).toList())),
              const SizedBox(height: 31),
              const Text('Applicazioni', style: TextStyle(fontSize: 15, color: Colors.white60, letterSpacing: .5)),
              const SizedBox(height: 17),
              Expanded(child: GridView.builder(
                physics: const BouncingScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, childAspectRatio: 1.5, crossAxisSpacing: 18, mainAxisSpacing: 18),
                itemCount: apps.length,
                itemBuilder: (context, i) => _AppTile(app: apps[i], active: selected == i, onTap: () => setState(() => selected = i)),
              )),
            ]),
          )),
          if (menu >= 0) Positioned.fill(child: GestureDetector(
            onTap: () => setState(() => menu = -1),
            child: Container(color: Colors.black.withValues(alpha: .42)),
          )),
          AnimatedPositioned(duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
            left: menu >= 0 ? 0 : -250, top: 0, bottom: 0, width: 250,
            child: Container(
              decoration: BoxDecoration(color: const Color(0xEE1B2027), border: Border(right: BorderSide(color: Colors.white.withValues(alpha: .12)))),
              padding: const EdgeInsets.fromLTRB(22, 32, 16, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const CircleAvatar(radius: 25, backgroundColor: Color(0xFF414A56), child: Icon(Icons.person_outline)),
                const SizedBox(height: 12), const Text('Profilo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 28),
                for (final item in const [(Icons.home_outlined,'Home'),(Icons.apps_rounded,'Applicazioni'),(Icons.search_rounded,'Cerca'),(Icons.star_outline_rounded,'Preferiti'),(Icons.settings_outlined,'Impostazioni')])
                  Padding(padding: const EdgeInsets.only(bottom: 9), child: Container(
                    decoration: BoxDecoration(color: menu == const ['Home','Applicazioni','Cerca','Preferiti','Impostazioni'].indexOf(item.$2) ? Colors.white.withValues(alpha: .12) : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                    child: ListTile(dense: true, leading: Icon(item.$1, color: Colors.white70), title: Text(item.$2, style: const TextStyle(fontSize: 14)), onTap: () => setState(() { menu = -1; if (item.$2 == 'Impostazioni') page = 1; })),
                  )),
              ]),
            )),
          if (page == 1) Positioned.fill(child: Container(color: background, padding: const EdgeInsets.all(40), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Text('Impostazioni', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)), const Spacer(), IconButton(onPressed: () => setState(() => page = 0), icon: const Icon(Icons.close))]),
            const SizedBox(height: 25), const Text('Aspetto', style: TextStyle(color: Colors.white60)),
            const SizedBox(height: 15),
            Wrap(spacing: 14, children: [
              for (final c in const [Color(0xFF101216),Color(0xFF123B42),Color(0xFF33254B),Color(0xFF45484D),Color(0xFF7A6546),Color(0xFFE8E7E2)])
                GestureDetector(onTap: () => setState(() { background = c; page = 0; }), child: Container(width: 54,height: 54, decoration: BoxDecoration(color: c,borderRadius: BorderRadius.circular(15),border: Border.all(color: Colors.white38)))),
            ]),
            const SizedBox(height: 25), const Text('MyTV OS 2026  •  Anteprima iniziale', style: TextStyle(color: Colors.white54)),
          ]))),
        ])),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  final TvApp app; final bool active; final bool large; final VoidCallback onTap;
  const _AppTile({required this.app, required this.active, required this.onTap, this.large = false});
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
      child: Stack(alignment: Alignment.center, children: [
        Icon(app.icon, size: large ? 42 : 34, color: app.color),
        if (active) Positioned(left: 7,right: 7,bottom: 7,child: Text(app.name, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.white70))),
      ]),
    ),
  );
}
