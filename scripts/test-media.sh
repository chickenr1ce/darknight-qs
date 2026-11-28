#!/usr/bin/env bash
# Headless gate for the media players: the persisted app filter in MprisPlayers.qml and
# the MprisLogic.js mapping (player key, app filter, repeat cycle, progress and
# seek, volume sync) run for real under node through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "media FAIL: $*" >&2; exit 1; }

# --- 5. the player app filter persists and its mapping lives in MprisLogic.js ---
MPLAYERS="$ROOT/services/MprisPlayers.qml"
grep -q 'name: "mpris-players"' "$MPLAYERS" \
    || fail "MprisPlayers does not persist the app filter"
grep -q 'import "MprisLogic.js" as MprisLogic' "$MPLAYERS" \
    || fail "MprisPlayers does not import MprisLogic.js"

# --- transport lives behind MprisPlayers: no surface drives a player directly ---
if grep -rnE '\.(togglePlaying|playPause|next|previous)\(\)' "$ROOT/modules" "$ROOT/windows" "$ROOT/components" "$ROOT/shell.qml" 2>/dev/null \
    | grep -v 'MprisPlayers\.'; then
    fail "a surface calls a transport method on a player; route it through MprisPlayers"
fi
if grep -rnE '\.(canGoNext|canGoPrevious|canTogglePlaying)\b' "$ROOT/modules" "$ROOT/windows" "$ROOT/components" 2>/dev/null; then
    fail "a surface reads a transport capability off a player; bind MprisPlayers.canNext/canPrevious/canPlayPause"
fi

node - "$ROOT/tests/qmljs.js" "$ROOT/services/MprisLogic.js" <<'NODEEOF'
// MprisLogic.playerKey lowercases and drops a .instance suffix;
// defaultAllowed hides the browser seed by exact token or substring;
// parseApps reads the persisted app map; sameApps compares label plus allowed;
// mergeApps keeps in-memory entries the file does not know; formatTime renders
// m:ss clamped at zero; nextLoopState cycles None -> Playlist -> Track -> None;
// progress/hasProgress/seekOffset are the single playback derivation the
// dashboard and lock screen share;
// syncedPlayerFor matches a playback stream to an allowlisted player.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('dashboard-data');
const mpris = qmljs.load(process.argv[3]);

const STATES = { None: 0, Track: 1, Playlist: 2 };
const key = (desktopEntry, identity, dbusName) => mpris.playerKey({ desktopEntry, identity, dbusName });
check('filter/key-desktop', key('Spotify', 'Spotify', ''), 'spotify');
check('filter/key-identity', key('', 'Mozilla firefox', ''), 'mozilla firefox');
check('filter/key-instance', key('', '', 'org.mpris.MediaPlayer2.firefox.instance_1_50'), 'org.mpris.mediaplayer2.firefox');
check('filter/key-null', mpris.playerKey(null), '');

check('filter/spotify', mpris.defaultAllowed('spotify'), true);
check('filter/firefox', mpris.defaultAllowed('firefox'), false);
check('filter/firefox-identity', mpris.defaultAllowed('mozilla firefox'), false);
check('filter/zen', mpris.defaultAllowed('zen'), false);
check('filter/zen-partial', mpris.defaultAllowed('citizen'), true);
check('filter/vlc', mpris.defaultAllowed('vlc'), true);

check('filter/parse-malformed', mpris.parseApps('{ not json'), {});
check('filter/parse-empty', mpris.parseApps('{"apps": {}}'), {});
check('filter/parse-label-fallback',
      mpris.parseApps('{"apps": {"firefox": {"allowed": false}}}')["firefox"],
      { label: 'firefox', allowed: false });
check('filter/parse-strict-allowed',
      mpris.parseApps('{"apps": {"vlc": {"label": "VLC", "allowed": 0}}}')["vlc"]["allowed"], true);
check('filter/merge-keeps-current',
      Object.keys(mpris.mergeApps(
          mpris.parseApps('{"apps": {"firefox": {"label": "Mozilla firefox", "allowed": false}}}'),
          { spotify: { label: 'Spotify', allowed: true } })).sort(),
      ['firefox', 'spotify']);
check('filter/merge-stored-wins',
      mpris.mergeApps(
          mpris.parseApps('{"apps": {"firefox": {"label": "Mozilla firefox", "allowed": false}}}'),
          { firefox: { label: 'old', allowed: true } })["firefox"]["allowed"],
      false);
check('filter/same-apps', mpris.sameApps({ a: { label: 'A', allowed: true } }, { a: { label: 'A', allowed: 1 } }), true);
check('filter/same-apps-allowed', mpris.sameApps({ a: { label: 'A', allowed: false } }, { a: { label: 'A', allowed: true } }), false);
check('filter/same-apps-label', mpris.sameApps({ a: { label: 'A', allowed: true } }, { a: { label: 'B', allowed: true } }), false);
check('filter/same-apps-keys', mpris.sameApps({ a: { label: 'A', allowed: true } }, {}), false);

const ctld = { dbusName: 'org.mpris.MediaPlayer2.playerctld', identity: 'Spotify' };
const spot = { dbusName: 'org.mpris.MediaPlayer2.spotify', identity: 'Spotify', desktopEntry: 'spotify' };
check('proxy/playerctld', mpris.isProxy(ctld), true);
check('proxy/mixed-case', mpris.isProxy({ dbusName: 'org.mpris.MediaPlayer2.PlayerCtld' }), true);
check('proxy/real', mpris.isProxy(spot), false);
check('proxy/null', mpris.isProxy(null), false);
check('proxy/real-players', mpris.realPlayers([ctld, spot]).map(p => p.dbusName), ['org.mpris.MediaPlayer2.spotify']);
check('proxy/real-players-null', mpris.realPlayers(null), []);
check('proxy/sync-skips-proxy',
      mpris.syncedPlayerFor({ isStream: true, properties: { 'application.name': 'Spotify' } }, [ctld, spot]).dbusName,
      'org.mpris.MediaPlayer2.spotify');

check('preferred/parse', mpris.parsePreferred('{"apps": {}, "preferred": " Spotify "}'), 'spotify');
check('preferred/parse-missing', mpris.parsePreferred('{"apps": {}}'), '');
check('preferred/parse-malformed', mpris.parsePreferred('{ not json'), '');
check('preferred/parse-non-string', mpris.parsePreferred('{"preferred": 3}'), '');
check('pick/preferred-wins', mpris.pickIndex(['vlc', 'discord', 'spotify'], 'spotify', 1, false), 2);
check('pick/manual-holds', mpris.pickIndex(['vlc', 'discord', 'spotify'], 'spotify', 1, true), 1);
check('pick/manual-gone-preferred', mpris.pickIndex(['vlc', 'spotify'], 'spotify', -1, true), 1);
check('pick/second-instance-kept', mpris.pickIndex(['firefox', 'firefox'], 'firefox', 1, false), 1);
check('pick/preferred-absent-keeps-current', mpris.pickIndex(['vlc', 'discord'], 'spotify', 1, false), 1);
check('pick/auto-keeps-current', mpris.pickIndex(['vlc', 'spotify'], '', 1, false), 1);
check('pick/current-gone', mpris.pickIndex(['vlc', 'spotify'], '', -1, false), 0);
check('pick/current-out-of-range', mpris.pickIndex(['vlc'], '', 3, false), 0);
check('pick/empty', mpris.pickIndex([], 'spotify', 2, false), 0);

// Transport guard: one rule per action, shared by the bar, dashboard and lock.
const calls = [];
const fake = extra => Object.assign({ canTogglePlaying: true, canGoNext: true, canGoPrevious: true,
    togglePlaying() { calls.push('t'); }, shuffleSupported: true, shuffle: false }, extra || {});
check('transport/play-pause-ok', mpris.canPlayPause(fake()), true);
check('transport/play-pause-cannot', mpris.canPlayPause(fake({ canTogglePlaying: false })), false);
check('transport/play-pause-null', mpris.canPlayPause(null), false);
check('transport/method-toggle', mpris.playPauseMethod(fake()), 'togglePlaying');
check('transport/method-fallback', mpris.playPauseMethod(fake({ togglePlaying: undefined, playPause() {} })), 'playPause');
check('transport/method-none', mpris.playPauseMethod(fake({ togglePlaying: undefined })), '');
check('transport/method-blocked', mpris.playPauseMethod(fake({ canTogglePlaying: false })), '');
check('transport/method-null', mpris.playPauseMethod(null), '');
check('transport/next-ok', mpris.canNext(fake()), true);
check('transport/next-cannot', mpris.canNext(fake({ canGoNext: false })), false);
check('transport/next-null', mpris.canNext(null), false);
check('transport/previous-ok', mpris.canPrevious(fake()), true);
check('transport/previous-cannot', mpris.canPrevious(fake({ canGoPrevious: false })), false);
check('transport/previous-null', mpris.canPrevious(null), false);
check('shuffle/toggles-on', mpris.nextShuffle(fake()), true);
check('shuffle/toggles-off', mpris.nextShuffle(fake({ shuffle: true })), false);
check('shuffle/unsupported-unchanged', mpris.nextShuffle(fake({ shuffleSupported: false, shuffle: true })), null);
check('shuffle/null-player', mpris.nextShuffle(null), null);

// Selection is one pure transition over plain ids and app keys. The preferred
// app wins; a scroll to another player holds until that player closes; a
// preferred change drops the hold; hiding the preferred app arrives as a
// preferred change plus a shrunk list.
const LIST = ['vlc', 'discord', 'spotify'];
const ev = (type, keys, preferred, extra) => Object.assign({ type, ids: keys.map(k => 'bus:' + k), keys, preferred }, extra || {});
const sel = (state, type, keys, preferred, extra) => mpris.select(state, ev(type, keys, preferred, extra));
const start = mpris.initialSelection();

check('select/empty', sel(start, 'players', [], 'spotify'), { index: 0, selected: null, manual: false });
check('select/empty-scroll', sel(start, 'scroll', [], '', { delta: 1 }), { index: 0, selected: null, manual: false });
check('select/first-no-preference', sel(start, 'players', LIST, '').index, 0);
const wins = sel(start, 'players', LIST, 'spotify');
check('select/preferred-wins', wins, { index: 2, selected: 'bus:spotify', manual: false });
const held = sel(wins, 'scroll', LIST, 'spotify', { delta: -1 });
check('select/scroll-holds', held, { index: 1, selected: 'bus:discord', manual: true });
check('select/hold-survives-list-change', sel(held, 'players', ['vlc', 'discord', 'spotify', 'mpv'], 'spotify'),
      { index: 1, selected: 'bus:discord', manual: true });
check('select/hold-released-on-close', sel(held, 'players', ['vlc', 'spotify'], 'spotify'),
      { index: 1, selected: 'bus:spotify', manual: false });
check('select/preferred-change-resets-hold', sel(held, 'preferred', LIST, 'vlc'),
      { index: 0, selected: 'bus:vlc', manual: false });
check('select/preferred-cleared-resets-hold', sel(held, 'preferred', LIST, ''),
      { index: 1, selected: 'bus:discord', manual: false });
check('select/allowed-hides-preferred', sel(sel(held, 'preferred', LIST, ''), 'players', ['vlc', 'discord'], ''),
      { index: 1, selected: 'bus:discord', manual: false });
check('select/scroll-to-preferred-no-hold', sel(held, 'scroll', LIST, 'spotify', { delta: 1 }),
      { index: 2, selected: 'bus:spotify', manual: false });
check('select/scroll-wrap-forward', sel(wins, 'scroll', LIST, 'spotify', { delta: 1 }).index, 0);
check('select/scroll-wrap-back', sel(sel(start, 'players', LIST, ''), 'scroll', LIST, '', { delta: -1 }).index, 2);
check('select/auto-keeps-last-picked', sel(sel(sel(start, 'players', LIST, ''), 'scroll', LIST, '', { delta: 1 }),
      'players', ['discord', 'vlc', 'spotify'], '').selected, 'bus:discord');
check('select/preferred-appears-takes-over', sel(sel(start, 'players', ['vlc'], 'spotify'), 'players', ['vlc', 'spotify'], 'spotify'),
      { index: 1, selected: 'bus:spotify', manual: false });
const twins = { type: 'players', ids: ['b1', 'b2'], keys: ['firefox', 'firefox'], preferred: 'firefox' };
check('select/second-instance-kept', mpris.select({ index: 1, selected: 'b2', manual: false }, twins).index, 1);

check('repeat/none', mpris.nextLoopState(0, STATES), 2);
check('repeat/playlist', mpris.nextLoopState(2, STATES), 1);
check('repeat/track', mpris.nextLoopState(1, STATES), 0);
check('repeat/cycle', [0, 2, 1].map(v => mpris.nextLoopState(v, STATES)), [2, 1, 0]);

check('time/zero', mpris.formatTime(0), '0:00');
check('time/seconds', mpris.formatTime(74), '1:14');
check('time/pad', mpris.formatTime(65), '1:05');
check('time/negative', mpris.formatTime(-5), '0:00');
check('time/long', mpris.formatTime(3725), '62:05');

// progress is the single playback rule: a player without length support, a
// zero or negative length, or a non-finite sample reads empty, and an
// overshoot pins to full. hasProgress is the same guard on its own, so a view
// can hide a track it cannot fill.
check('progress/mid', mpris.progress(30, 120, true), 0.25);
check('progress/start', mpris.progress(0, 120, true), 0);
check('progress/full', mpris.progress(120, 120, true), 1);
check('progress/past-end', mpris.progress(150, 120, true), 1);
check('progress/negative', mpris.progress(-5, 120, true), 0);
check('progress/no-length-support', mpris.progress(30, 120, false), 0);
check('progress/zero-length', mpris.progress(30, 0, true), 0);
check('progress/nan-position', mpris.progress(NaN, 120, true), 0);
check('progress/nan-length', mpris.progress(30, NaN, true), 0);
check('progress/inf-length', mpris.progress(30, Infinity, true), 0);

check('has-progress/yes', mpris.hasProgress(120, true), true);
check('has-progress/no-length-support', mpris.hasProgress(120, false), false);
check('has-progress/zero', mpris.hasProgress(0, true), false);
check('has-progress/negative', mpris.hasProgress(-1, true), false);
check('has-progress/nan', mpris.hasProgress(NaN, true), false);
check('has-progress/inf', mpris.hasProgress(Infinity, true), false);

// seekOffset is the relative offset MprisPlayer.seek() takes: the target
// position minus the current one, with the ratio clamped to the track.
check('seek/mid', mpris.seekOffset(0.5, 120, 30), 30);
check('seek/back', mpris.seekOffset(0.25, 120, 60), -30);
check('seek/clamp-high', mpris.seekOffset(1.4, 120, 30), 90);
check('seek/clamp-low', mpris.seekOffset(-0.5, 120, 30), -30);
check('seek/zero-length', mpris.seekOffset(0.5, 0, 0), 0);
check('seek/negative-length', mpris.seekOffset(0.5, -120, 30), 0);
check('seek/inf-length', mpris.seekOffset(0.5, Infinity, 30), 0);
check('seek/nan-ratio', mpris.seekOffset(NaN, 120, 30), 0);
check('seek/nan-length', mpris.seekOffset(0.5, NaN, 30), 0);
check('seek/nan-position', mpris.seekOffset(0.5, 120, NaN), 0);

// syncedPlayerFor is the app-stream slider's second write: a stream matches a
// player only when both resolve to the same allowlisted key, so Spotify (whose
// MPRIS volume is its output stream volume) matches and a browser or mpv
// (whose MPRIS volume is a separate element volume) never does. The stream key
// reads application.name, then the process binary, then the node name, and the
// player key is playerKey. Only a stream node is a candidate, so a sink reads
// null even when it is named like an allowlisted app.
const SYNC_STREAM = { id: 80, name: 'spotify', isStream: true, properties: {
    'media.class': 'Stream/Output/Audio',
    'application.name': 'spotify',
    'application.process.binary': 'spotify',
    'media.name': 'Spotify'
} };
const FIREFOX_STREAM = { id: 71, name: 'Firefox', isStream: true, properties: {
    'media.class': 'Stream/Output/Audio',
    'application.name': 'Firefox',
    'application.process.binary': 'firefox',
    'media.name': 'Home / X'
} };
const SYNC_PLAYER = { desktopEntry: 'spotify', identity: 'Spotify', dbusName: 'org.mpris.MediaPlayer2.spotify' };
const FIREFOX_PLAYER = { desktopEntry: 'firefox', identity: 'Mozilla Firefox', dbusName: 'org.mpris.MediaPlayer2.firefox.instance_1_50' };

check('sync/spotify', mpris.syncedPlayerFor(SYNC_STREAM, [SYNC_PLAYER]), SYNC_PLAYER);
check('sync/case-insensitive', mpris.syncedPlayerFor({ isStream: true, properties: { 'application.name': 'SPOTIFY' } }, [SYNC_PLAYER]), SYNC_PLAYER);
check('sync/binary-fallback', mpris.syncedPlayerFor({ isStream: true, properties: { 'application.process.binary': 'spotify' } }, [SYNC_PLAYER]), SYNC_PLAYER);
check('sync/node-name-fallback', mpris.syncedPlayerFor({ isStream: true, name: 'spotify', properties: {} }, [SYNC_PLAYER]), SYNC_PLAYER);
check('sync/skips-null-player', mpris.syncedPlayerFor(SYNC_STREAM, [null, SYNC_PLAYER]), SYNC_PLAYER);
check('sync/skips-other-player', mpris.syncedPlayerFor(SYNC_STREAM, [FIREFOX_PLAYER, SYNC_PLAYER]), SYNC_PLAYER);
check('sync/firefox', mpris.syncedPlayerFor(FIREFOX_STREAM, [FIREFOX_PLAYER]), null);
check('sync/mpv', mpris.syncedPlayerFor({ isStream: true, properties: { 'application.name': 'mpv' } }, [{ desktopEntry: 'mpv', identity: 'mpv' }]), null);
check('sync/no-player', mpris.syncedPlayerFor(SYNC_STREAM, [FIREFOX_PLAYER]), null);
check('sync/no-players', mpris.syncedPlayerFor(SYNC_STREAM, []), null);
check('sync/null-players', mpris.syncedPlayerFor(SYNC_STREAM, null), null);
check('sync/no-name', mpris.syncedPlayerFor({ isStream: true, properties: {} }, [SYNC_PLAYER]), null);
check('sync/sink', mpris.syncedPlayerFor({ isSink: true, isStream: false, audio: {}, name: 'alsa_output.pci-0000_28_00.1.hdmi-stereo', properties: { 'media.class': 'Audio/Sink' } }, [SYNC_PLAYER]), null);
check('sync/sink-named-spotify', mpris.syncedPlayerFor({ isSink: true, isStream: false, audio: {}, name: 'spotify', properties: { 'application.name': 'spotify' } }, [SYNC_PLAYER]), null);
check('sync/null-node', mpris.syncedPlayerFor(null, [SYNC_PLAYER]), null);
check('sync/null-both', mpris.syncedPlayerFor(null, null), null);
const FLATPAK_PLAYER = { desktopEntry: 'com.spotify.Client', identity: 'Spotify', dbusName: 'org.mpris.MediaPlayer2.spotify' };
check('sync/flatpak', mpris.syncedPlayerFor(SYNC_STREAM, [FLATPAK_PLAYER]), FLATPAK_PLAYER);
const BUS_ONLY_PLAYER = { dbusName: 'org.mpris.MediaPlayer2.spotify.instance123' };
check('sync/dbus-name', mpris.syncedPlayerFor(SYNC_STREAM, [BUS_ONLY_PLAYER]), BUS_ONLY_PLAYER);
check('sync/ncspot', mpris.syncedPlayerFor({ isStream: true, properties: { 'application.name': 'ncspot' } }, [{ desktopEntry: 'ncspot', identity: 'ncspot', dbusName: 'org.mpris.MediaPlayer2.ncspot' }]), null);
NODEEOF

echo "media: all ok"
