import 'package:socialdeck/shared/session_save_guard.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/features/party/data/firebase_party_repository.dart';
import 'game_start_preview_page.dart';
import 'test_player_pool.dart';

class DevPlayer {
  const DevPlayer(this.email, this.password, this.uid, this.name);
  final String email, password, uid, name;
}

// No shared credentials: each developer injects their own local debug configuration.
List<DevPlayer> parseDevPlayers(String value) {
  final decoded = jsonDecode(value) as List<dynamic>;
  if (decoded.length != 8)
    throw const FormatException('Expected eight test accounts.');
  final result =
      decoded.map((entry) {
        final data = entry as Map<String, dynamic>;
        final fields = ['email', 'password', 'uid', 'username'];
        if (fields.any(
          (key) => data[key] is! String || (data[key] as String).isEmpty,
        )) {
          throw const FormatException('Incomplete test account.');
        }
        return DevPlayer(
          data['email'],
          data['password'],
          data['uid'],
          data['username'],
        );
      }).toList();
  if (result.map((p) => p.uid).toSet().length != 8)
    throw const FormatException('Duplicate test account.');
  return result;
}

/// Account-keyed destinations; never share one player's navigation with another.
class DevPlayerDestinations {
  final Map<String, String> _locations = {};
  void remember(String uid, String location) {
    // Dev controls are not a gameplay destination to reopen on every switch.
    if (!location.startsWith('/dev/')) _locations[uid] = location;
  }

  String destination(String uid) => _locations[uid] ?? '/home';
  void reset() => _locations.clear();
}

class FirebasePlayerTestSession extends ChangeNotifier {
  static final instance = FirebasePlayerTestSession();
  List<DevPlayer> accounts = [];
  bool enabled = false, busy = false;
  int count = 4, selected = 0;
  String? error;
  String status = '';
  final destinations = DevPlayerDestinations();
  final _pool = TestPlayerPoolClient();
  bool get usesPool =>
      const String.fromEnvironment('SOCIALDECK_TEST_ACCOUNTS').isEmpty;

  Future<void> restoreAfterRestart() async {
    if (!kDebugMode || !usesPool || Firebase.app().options.projectId != 'socialdeck-dev') return;
    final auth = FirebaseAuth.instance;
    final user = await auth.authStateChanges().first;
    try {
      await restoreSharedTestLogin(
        uid: user?.uid,
        resume: () async {
          await _prepareAccounts(4, reserve: false);
          count = accounts.length;
          selected = accounts.indexWhere((a) => a.uid == user!.uid);
          enabled = true;
          error = null;
        },
        signOut: () async {
          if (auth.currentUser?.uid == user?.uid) await auth.signOut();
        },
      );
    } catch (_) {
      // A temporary network failure must not destroy the saved login.
      error = 'Could not resume test players. Check your connection and resume from Dev Tools.';
    }
  }

  Future<void> _prepareAccounts(int size, {required bool reserve}) async {
    _load();
    if (!usesPool) return;
    final players = await _pool.load(size, reserve: reserve);
    accounts = players.map((p) => DevPlayer('', '', p.uid, p.name)).toList();
    _pool.keepAlive(
      busy: () => busy,
      onError: () {
        error =
            'Could not renew test players. Check your connection or sign in again.';
        notifyListeners();
      },
    );
  }

  Future<void> _authenticate(FirebaseAuth auth, DevPlayer account) async {
    if (usesPool) {
      await _pool.signIn(auth, account.uid);
    } else {
      await auth.signInWithEmailAndPassword(
        email: account.email,
        password: account.password,
      );
    }
  }

  Future<void> finishTesting(GoRouter router) async {
    if (busy || SessionSaveGuard.instance.saving) return;
    busy = true;
    status = 'Releasing test players';
    notifyListeners();
    try {
      if (usesPool) await _pool.release();
      resetDevPlayerRoute(router);
      await FirebaseAuth.instance.signOut();
      accounts = [];
      destinations.reset();
      enabled = false;
      error = null;
    } catch (e) {
      error =
          e is StateError
              ? e.message.toString()
              : 'Could not release players. Please retry.';
    } finally {
      busy = false;
      status = '';
      notifyListeners();
    }
  }

  void _load() {
    if (!kDebugMode || Firebase.app().options.projectId != 'socialdeck-dev') {
      throw StateError(
        'Player switching is limited to debug builds on socialdeck-dev.',
      );
    }
    const encoded = String.fromEnvironment('SOCIALDECK_TEST_ACCOUNTS');
    if (encoded.isEmpty) return;
    if (accounts.isEmpty)
      accounts = parseDevPlayers(utf8.decode(base64Decode(encoded)));
  }

  Future<void> resumeSwitcher(int size) async {
    if (busy || SessionSaveGuard.instance.saving) return;
    try {
      busy = true;
      notifyListeners();
      await _prepareAccounts(size, reserve: false);
      count = usesPool ? accounts.length : size.clamp(4, 8);
      final index = accounts.indexWhere(
        (a) => a.uid == FirebaseAuth.instance.currentUser?.uid,
      );
      selected = index >= 0 && index < count ? index : 0;
      enabled = true;
      error = null;
    } catch (e) {
      error =
          e is StateError
              ? e.message.toString()
              : 'Could not resume test players.';
    } finally {
      busy = false;
    }
    notifyListeners();
  }

  Future<void> startFresh(int size, GoRouter router) async {
    if (busy || SessionSaveGuard.instance.saving) return;
    try {
      if (size < 4 || size > 8) throw StateError('Choose 4 to 8 players.');
      busy = true;
      status = 'Reserving test players';
      notifyListeners();
      await _prepareAccounts(size, reserve: true);
      enabled = true;
      error = null;
      count = size;
      status = 'Leaving previous parties';
      notifyListeners();
      // Each member performs normal writes as their own Firebase identity.
      // Secondary apps keep the visible account stable during setup.
      for (var i = 0; i < count; i++) {
        final account = accounts[i];
        final appName = 'player-test-${account.uid}';
        final matches = Firebase.apps.where((app) => app.name == appName);
        final app =
            matches.isEmpty
                ? await Firebase.initializeApp(
                  name: appName,
                  options: Firebase.app().options,
                )
                : matches.first;
        final auth = FirebaseAuth.instanceFor(app: app);
        await _authenticate(auth, account);
        if (auth.currentUser?.uid != account.uid)
          throw StateError('Test identity mismatch.');
        final db = FirebaseFirestore.instanceFor(app: app);
        final repo = FirebasePartyRepository(
          uid: account.uid,
          auth: auth,
          firestore: db,
        );
        final active =
            (await db
                    .doc('partySessions/${account.uid}')
                    .get(
                      const GetOptions(source: Source.server),
                    )).data()?['partyId']
                as String?;
        if (active != null) {
          // Normal leave transfers host ownership when needed. Do not disband
          // other people's parties or bypass membership/security rules.
          await repo.leaveParty(active);
        }
        final remaining =
            (await db
                .doc('partySessions/${account.uid}')
                .get(
                  const GetOptions(source: Source.server),
                )).data()?['partyId'];
        if (remaining != null) {
          throw StateError(
            'Player ${i + 1} could not leave their previous party.',
          );
        }
        status = '${i + 1}/$count ready at Home';
        notifyListeners();
      }
      destinations.reset();
      await _signIn(0, router, restore: false);
    } catch (e) {
      error =
          e is StateError
              ? e.message.toString()
              : e is FirebaseException
              ? 'Firebase: ${e.code}'
              : 'Could not prepare test accounts.';
    } finally {
      busy = false;
      status = '';
      notifyListeners();
    }
  }

  Future<void> switchPlayer(int index, GoRouter router) async {
    if (SessionSaveGuard.instance.saving || busy || index < 0 || index >= count)
      return;
    if (accounts.isNotEmpty &&
        FirebaseAuth.instance.currentUser?.uid == accounts[index].uid)
      return;
    try {
      _load();
      enabled = true;
      busy = true;
      error = null;
      status = 'Signing in as player ${index + 1}';
      notifyListeners();
      await _signIn(index, router);
    } catch (e) {
      error =
          e is FirebaseException
              ? 'Sign-in failed: ${e.code}'
              : 'Could not switch player.';
    } finally {
      busy = false;
      status = '';
      notifyListeners();
    }
  }

  Future<void> _signIn(
    int index,
    GoRouter router, {
    bool restore = true,
  }) async {
    final account = accounts[index];
    final auth = FirebaseAuth.instance;
    final previousUid = auth.currentUser?.uid;
    if (restore &&
        previousUid != null &&
        accounts.any((a) => a.uid == previousUid)) {
      destinations.remember(
        previousUid,
        router.routerDelegate.currentConfiguration.uri.toString(),
      );
    }
    // Dispose the outgoing account's subscriptions before changing identity.
    // The temporary Home route is covered by the busy switcher.
    resetDevPlayerRoute(router);
    await WidgetsBinding.instance.endOfFrame;
    try {
      await _authenticate(auth, account);
      if (auth.currentUser?.uid != account.uid)
        throw StateError('Test identity mismatch.');
      selected = index;
      await WidgetsBinding.instance.endOfFrame;
      var target = restore ? destinations.destination(account.uid) : '/home';
      // The party may have ended while another account was being controlled.
      // Reopening a playing party lets its existing entry logic restore the
      // CURRENT shared round, saved pick/vote, and server clock.
      final partyMatch = RegExp(
        r'^/home/party/(\d{6})(?:$|[/?])',
      ).firstMatch(target);
      if (partyMatch != null) {
        final active =
            (await FirebaseFirestore.instance
                .doc('partySessions/${account.uid}')
                .get(
                  const GetOptions(source: Source.server),
                )).data()?['partyId'];
        if (active != partyMatch.group(1)) target = '/home';
      }
      router.go(target);
      await WidgetsBinding.instance.endOfFrame;
    } catch (_) {
      if (previousUid != null && auth.currentUser?.uid == previousUid) {
        router.go(destinations.destination(previousUid));
      }
      rethrow;
    }
  }

  void hide() {
    if (!busy && !SessionSaveGuard.instance.saving) {
      enabled = false;
      notifyListeners();
    }
  }
}

/// App-level debug chrome stays visible above setup, card selection and gameplay.
class FirebasePlayerSwitcher extends StatelessWidget {
  const FirebasePlayerSwitcher({
    super.key,
    required this.child,
    required this.router,
  });
  final Widget child;
  final GoRouter router;
  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return child;
    final session = FirebasePlayerTestSession.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([session, SessionSaveGuard.instance]),
      builder: (_, __) {
        if (!session.enabled) return child;
        return Column(
          children: [
            Material(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    children: [
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Test player:'),
                          for (var i = 0; i < session.count; i++)
                            ChoiceChip(
                              label: Text(i == 0 ? 'Host' : '${i + 1}'),
                              selected: session.selected == i,
                              onSelected:
                                  (session.busy ||
                                          SessionSaveGuard.instance.saving)
                                      ? null
                                      : (_) => session.switchPlayer(i, router),
                            ),
                          IconButton(
                            onPressed:
                                (session.busy ||
                                        SessionSaveGuard.instance.saving)
                                    ? null
                                    : session.hide,
                            icon: const Icon(
                              Icons.close,
                              semanticLabel: 'Hide switcher',
                            ),
                          ),
                        ],
                      ),
                      if (session.busy) Text(session.status),
                      if (SessionSaveGuard.instance.saving)
                        const Text(
                          'Saving cards - please wait before switching players.',
                        ),
                      if (session.error != null)
                        Text(
                          session.error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AbsorbPointer(absorbing: session.busy, child: child),
                  if (session.busy)
                    ColoredBox(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class FirebasePlayersDevPage extends StatefulWidget {
  const FirebasePlayersDevPage({super.key});
  @override
  State<FirebasePlayersDevPage> createState() => _FirebasePlayersDevPageState();
}

class _FirebasePlayersDevPageState extends State<FirebasePlayersDevPage> {
  int _count = 4;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Host Lobby Test')),
    body: ListenableBuilder(
      listenable: FirebasePlayerTestSession.instance,
      builder: (_, __) {
        final session = FirebasePlayerTestSession.instance;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Real Firebase test players',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const Text(
              'Choose 4–8 real test accounts. Start fresh makes each selected account leave its old party, then opens Home as Host. It does not create or join a new party.',
            ),
            DropdownButton<int>(
              isExpanded: true,
              value: _count,
              items: [
                for (var n = 4; n <= 8; n++)
                  DropdownMenuItem(value: n, child: Text('$n players')),
              ],
              onChanged:
                  session.busy ? null : (n) => setState(() => _count = n!),
            ),
            FilledButton(
              onPressed:
                  session.busy
                      ? null
                      : () => session.startFresh(_count, GoRouter.of(context)),
              child: const Text('Start fresh at Home'),
            ),
            TextButton(
              onPressed:
                  session.busy ? null : () => session.resumeSwitcher(_count),
              child: const Text('Resume switcher — keep current parties'),
            ),
            TextButton(
              onPressed:
                  session.busy
                      ? null
                      : () => session.finishTesting(GoRouter.of(context)),
              child: const Text(
                'Finish testing — release players and sign out',
              ),
            ),
            const Text(
              'Shared pool: 20 players, assigned in rotation. Players already in use are skipped. Finish testing releases them; abandoned sessions expire after 30 minutes. Decks stay with the shared accounts.',
            ),
            const Text(
              'Create a party yourself as Host. Switch players at the top, then join using the party code. Switching returns each player to their saved screen and preserves their party. Only Start fresh resets everyone to Home. Pick cards and Ready normally.',
            ),
            const Text(
              'Switching views does not pause shared game timers. This tests real identities sequentially; use multiple emulators for simultaneous play.',
            ),
            if (session.error != null) Text(session.error!),
            const Divider(),
            TextButton(
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const GameStartPreviewPage(),
                    ),
                  ),
              child: const Text('Countdown preview only (no AI calls)'),
            ),
          ],
        );
      },
    ),
  );
}

// Imperative gameplay pages are above GoRouter's saved party destination.
void resetDevPlayerRoute(GoRouter router) {
  router.routerDelegate.navigatorKey.currentState?.popUntil(
    (route) => route.isFirst,
  );
  router.go('/home');
}
