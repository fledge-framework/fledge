/// Steam networking for Fledge: fledge_net over Steam Networking Messages
/// (Valve's relays and NAT traversal, so friends join with no port
/// forwarding), with Steam player identities (`steam:<SteamID64>`).
///
/// - [Steam]: loads and initialises the Steamworks API.
/// - [SteamTransport]: a fledge_net transport between Steam users.
/// - [SteamIdentityProvider] / [SteamIdentityVerifier]: player identities
///   that Steam vouches for.
/// - [SteamInput] (through `Steam.startInput`): Steam Input, which reads
///   controllers through Steam: actions, action sets, the pad's real type,
///   what button an action is on, vibration.
/// - [SteamCoop]: hosting and joining through a Steam lobby, with overlay
///   invites and "Join Game".
library;

export 'src/bindings.dart' show SteamInitResult;
export 'src/coop.dart';
export 'src/input_bindings.dart' show SteamInputApi;
export 'src/steam.dart';
export 'src/steam_input.dart';
export 'src/transport.dart';
