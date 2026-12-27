# fledge_net_steam

Steam networking for [Fledge](https://fledge-framework.dev): [`fledge_net`](https://pub.dev/packages/fledge_net) over Steam Networking Messages, with Steam player identities. Friends host and join through Valve's relays with NAT traversal, so nobody forwards ports, and Steam authenticates who every datagram is from.

## Requirements

- Desktop (Windows, Linux, macOS). Uses `dart:ffi`; no web.
- The Steam client running and logged in.
- The `steam_api` library from the [Steamworks SDK](https://partner.steamgames.com/) (`sdk/redistributable_bin/`: `win64/steam_api64.dll`, `linux64/libsteam_api.so`, `osx/libsteam_api.dylib`), shipped next to your executable or loaded from a path. The SDK's license lets you redistribute these libraries with your game; this package doesn't include them.
- An app id: your game's, or 480 (Valve's "Spacewar" test app) during development.

## Quick start

```dart
import 'package:fledge_net/fledge_net.dart';
import 'package:fledge_net_steam/fledge_net_steam.dart';

final steam = Steam.init(appId: 480); // throws SteamException if Steam isn't up

final config = NetworkConfig(
  identityProvider: SteamIdentityProvider(steam),   // steam:<SteamID64>
  identityVerifier: const SteamIdentityVerifier(),  // only from that user
  disconnectPolicy: OwnedEntityPolicy.holdForReturn,
);

// Host:
await session.host(transport: SteamTransport(steam));

// A friend, with the host's SteamID64:
await session.join(
  'steam:76561198000000000',
  0,
  transport: SteamTransport(steam),
);

// On exit:
steam.shutdown();
```

## Lobbies, invites and "Join Game"

`SteamCoop` hosts and joins through a Steam lobby, the way players expect:

```dart
final coop = SteamCoop(steam, steam);

// Host: open a friends-only lobby, start hosting, advertise "Join Game".
await coop.host(session, maxPlayers: 4);
coop.invite(); // the Steam overlay's invite dialog

// Friend, while running: accepting an invite or "Join Game".
steam.lobbyJoinRequests.listen((lobby) => coop.join(session, lobby));

// Friend, when Steam launched the game to join (`+connect_lobby <id>`).
final pending = Steam.lobbyFromArgs(args); // main(List<String> args)
if (pending != null) await coop.join(session, pending);
```

- The lobby only names the host (`SteamCoop.hostKey`, falling back to the lobby owner) and, given `SteamCoop(..., version: '1.2.0')`, the build hosting it (`SteamCoop.versionKey`): `join` turns away a lobby from any other build before connecting, with `coop.lastError == SteamCoop.versionMismatch`. The game runs over `SteamTransport`, and the host's handshake still decides who gets in.
- Hosting sets the rich presence `connect` string, which puts "Join Game" on the player in friends' lists; leaving clears it.
- `Steam` runs Steam's callbacks itself (every `pumpInterval`), so invites arrive in menus, before any session exists.
- The lower-level calls (`createLobby`, `joinLobby`, `setLobbyData`, `lobbyMembers`, `openInviteDialog`, `setRichPresence`) are on `Steam` through the `SteamMatchmaking` interface.

## Shipping

Ship the `steam_api` library with the game, where `Steam.init` looks first (`Steam.bundledLibraryPaths`): next to the executable on Windows, in the bundle's `lib/` on Linux, in the app's `Contents/Frameworks/` on macOS. A game launched by Steam needs no `steam_appid.txt`; `Steam.init` only writes one when Steam didn't launch it.

## How it fits fledge_net

- **Addresses** are Steam users: `NetAddress('steam:<SteamID64>', 0)` (`steamAddress`). The host part is the same string as the user's player identity. `SteamTransport` resolves `steam:` hosts itself, so they never reach DNS.
- **Datagrams** go unreliable and unbuffered: fledge_net does its own reliability, ordering and fragmentation, so it behaves the same over Steam as over UDP.
- **Encryption**: `NetworkConfig.enableEncryption` works over Steam, but it adds little: Steam already relays the traffic and authenticates each sender, and the pre-shared key still has to reach every player out of band.
- **Sessions** started by others are accepted by default (`acceptSession`); who may actually join is decided by the host's handshake (password, identity verifier). `SteamCoop(steam, steam, friends: steam)` narrows that to the host's friends and lobby members (invites and "Join Game"): see `SteamCoop.mayJoin`.
- **Identities**: `SteamIdentityProvider` presents `steam:<SteamID64>` with no proof, and `SteamIdentityVerifier` accepts it only when the connect came from that Steam user, whom Steam has authenticated. To accept LAN `dev:` players on the same host, combine verifiers: `SchemeVerifier({'steam': const SteamIdentityVerifier(), 'dev': const TrustingVerifier()})`.

## Steam Input

`Steam.startInput()` starts Steam Input (`ISteamInput`), which reads controllers through Steam: the player's own remapping, the pad's real type, and which button an action is on. It returns a `SteamInput` (a `SteamControllers`, the interface to code against and fake in tests).

```dart
final input = steam.startInput(manifestPath: '/path/to/game_actions_<appid>.vdf');
final colony = input.actionSet('colony');
final jump = input.digital('jump');
final move = input.analog('move');

// Each frame, before reading (Steam Input doesn't update itself under the
// manual callback dispatch `Steam` uses):
input.runFrame();
for (final pad in input.controllers) {
  input.activate(pad, colony);
  final pressed = input.digitalData(pad, jump).pressed;
  final stick = input.analogData(pad, move); // +y is up
}
input.connections.listen((c) => print('${c.handle} ${c.connected}'));
```

- The game ships an In-Game Actions file (`game_actions_<appid>.vdf`) naming its action sets and actions. Handles are looked up by name alone, so **every action name must be unique across the whole file**, not only within its set.
- `start` runs `Init` with explicit `RunFrame`, then `EnableDeviceCallbacks`: Steam posts no connect or disconnect callbacks until asked, and they arrive through `Steam`'s own callback pump.
- An action that isn't active (another action set is on, or the overlay has the pad) reads as released.
- `digitalOrigins` / `analogOrigins` say which physical inputs an action is on as the player bound it; `originFromXbox` gives the origin of an Xbox button to compare them with; `originName` names one and `glyphPath` finds Steam's picture of it; `openBindingPanel` opens Steam's remapping screen; `vibrate` rumbles a pad.
- Steam Input is loaded on its own: a library without it fails `startInput` (an `ArgumentError` naming the missing function, found when it starts, not later; or a `SteamInputException` if Steam refuses to start or refuses the manifest path, in which case nothing is left running), never networking. `Steam.shutdown` stops it first.

## Development

- `Steam.init(appId: 480)` writes a `steam_appid.txt` with the id to the current directory if none is there, which is how Steam learns the app of a game not launched through it. Keep it out of version control. Builds launched by Steam pass no `appId`.
- `Steam.init(libraryPath: …)` loads the library from an extracted SDK instead of next to the executable.
- Tests use a fake Steam network (`SteamNetworking` is the seam), so they run without Steam. `test/bindings_test.dart` checks every bound function exists in the real library when `STEAMWORKS_SDK` points at an extracted SDK.

## Documentation

See the [Steam page](https://fledge-framework.dev/docs/networking/steam) of the Fledge networking docs.

## License

Apache 2.0. The Steamworks SDK and its libraries are Valve's, under the Steamworks SDK license.
