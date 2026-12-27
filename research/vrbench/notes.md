# vrbench - how to CONFIRM Half-Life: Alyx performance through WiVRn (notes)

Status: IN PROGRESS (written 2026-12-25 ~01:45 IST, updated as work proceeds). Nothing was launched.
Everything below is from source at the exact installed versions plus `strings` of the installed
binaries. "S:" = source file:line in the clones, "B:" = confirmed in installed-binary strings,
"L:" = seen in the real server log of 2026-11-30 (`~/quest-vr/wivrn-server.log`).

Scratch (may vanish at reboot, /tmp): /tmp/claude-1000/s/636070216090/scratchpad/wf1/vrbench
  src/wivrn  = tag v26.11, commit b0c05813 (2026-11-28)  [git describe --tags]
  src/monado = commit 8b259763 = exactly WiVRn's pinned `monado-rev` file
  src/xrizer = commit a1216c7 "Bump version to 0.6"
  strings/*.txt = strings of installed wivrn-server, wivrnctl, wivrn-dashboard, libmonado_wivrn.so,
                  libopenxr_wivrn.so, xrizer vrclient.so; strings/hla/ = Alyx DLL strings

## 1. WiVRn server - what can be observed from the PC

### 1a. wivrnctl (S: tools/wivrnctl/main.cpp:337-379)
Subcommands: pair, unpair, rename, list-paired, stop-server, disconnect, tab.  NO statistics command.

### 1b. D-Bus (S: dbus/io.github.wivrn.Server.xml) bus name/object io.github.wivrn.Server /io/github/wivrn/Server
Properties (read): HeadsetConnected(b) SessionRunning(b) SteamCommand(s) JsonConfiguration(s, rw)
Bitrate(u) AvailableRefreshRates(ad) PreferredRefreshRate(d) SpeakerChannels.. HandTracking EyeGaze
FaceTracking SupportedCodecs(as) SystemName(s) Pin KnownKeys PairingEnabled EncryptionEnabled ClientTab.
Methods: Disconnect Quit RevokeKey RenameKey EnablePairing DisablePairing SetClientTab. Signal ServerError.
=> Gives: connected?, session running?, bitrate setting, refresh-rate setting. NO fps / frame time / latency.

### 1c. Server log lines that carry numbers
- "Encoder configuration:" block with per-stream "* vaapi (h264 8-bit) / size: WxH / bitrate: N Mbit/s"
  (S: server/encoder/encoder_settings.cpp:77-87, U_LOG_I).  L: on 2026-11-30 it printed
  1280x1408 @ 24.6 Mbit/s for each eye + 1280x704 @ 0.6 (alpha)  => stream was 1280x1408 per eye, ~50 Mbit/s.
- "requesting refresh rate: %.0f (app rate %.1f)" (S: server/driver/wivrn_session.cpp:1060) - ONLY when
  the headset refresh-rate setting is "automatic" (preferred_refresh_rate == 0); evaluated every 10 s;
  app rate = 1 s / max(cpu_time, gpu_time) smoothed (S: server/driver/app_pacer.cpp:116,219-220,248-254).
  It is the rate the app COULD reach, not delivered fps.
- "request refresh rate: %fHz" (S: server/compositor/compositor.cpp:547) = app-side xrRequestDisplayRefreshRate.
  L: 78 times, always 0.000000 Hz.
- "compositor timeout" (compositor.cpp:510, WARN), "encode error" (:639), "IDR frame needed on stream N".
- With XRT_COMPOSITOR_LOG=debug: "frame %ld commit %d layers" once per composited frame
  (compositor.cpp:283) and "Framerate change from .. to .." (:807).  The first is a per-frame
  line => count per second = frames the compositor committed (but see caveat in section "metrics").
- Client connect block: "Client info: application_name: 'hlvr' pid: N" (L: seen) = proof the game attached.
- "Session state changed: XR_SESSION_STATE_{VISIBLE,FOCUSED,...}", "user presence changed to true/false" (L).

### 1d. Environment variables (S + B)
Present in installed wivrn-server strings: XRT_COMPOSITOR_LOG, IPC_LOG, WIVRN_DUMP_VIDEO, WIVRN_DUMP(_<pose id>),
WIVRN_CLIENT_MARGIN_MS, U_PACING_APP_MIN_MARGIN_MS, FFMPEG_LOG_LEVEL, WIVRN_FORCE_EXTENSIONS.
Present in installed libopenxr_wivrn.so (this library is loaded INSIDE the game): OXR_FRAME_TIMING_SPEW,
OXR_VIEWPORT_SCALE_PERCENTAGE, OXR_DEBUG_ENTRYPOINTS, XRT_COMPOSITOR_LOG, IPC_LOG.
NOT in the installed binaries (0 hits): XRT_METRICS_FILE, U_PACING_APP_LOG, XRT_TRACING, WIVRN_TRACING,
"perfetto", "percetto" => Monado metrics file and Perfetto tracing are NOT available in the flatpak build
(docs/profiling.md: needs WIVRN_USE_PERFETTO=ON at build time).

### 1e. Headset timing feedback (S: common/wivrn_packets.h:654-672)
struct feedback {frame_index, stream_index, encode_begin, encode_end, send_begin, send_end,
received_first_packet, received_last_packet, sent_to_decoder, received_from_decoder, blitted, displayed,
times_displayed}.  Server use: wivrn_session.cpp:801-819 -> only Perfetto instants (compiled out here)
and compositor/pacer.cpp:130-167 (99.5th percentile of decode latency -> frame scheduling).
=> In 26.11 release builds the feedback is NOT written anywhere. No statistics dump / CSV of timings.
The only CSV logger is WIVRN_DUMP_<pose id> (pose_list.cpp:96-98) = tracking poses, not performance.
WIVRN_DUMP_VIDEO=/path writes the encoded bitstream per stream (/path-0.h264 ...) (video_encoder.cpp:166):
frame count and bytes of what is sent can be derived from it offline (ffprobe) - large files.

## 2. Headset client settings
- Stored in the headset: <app files dir>/client.json (S: client/application.cpp:1510,1673;
  client/configuration.cpp:318-354,385). Keys: resolution_scale (default 1.2), bitrate_bps (default 50e6),
  preferred_refresh_rate (0 = automatic), minimum_refresh_rate, fps_divider, stream_scale (default 0.5
  without eye tracking, 0.3 with), codec, bit_depth, usb_network, high_power_mode, ...
- Sent to server in headset_info_packet (S: common/wivrn_packets.h:319-371; client/scenes/stream.cpp:260-267):
  render_eye = OpenXR recommended size * resolution_scale ; stream_eye = render_eye * stream_scale.
- Server: HMD size shown to the game = render_eye (S: server/driver/wivrn_hmd.cpp:98-128);
  encoder size = align(stream_eye, 64) (S: server/encoder/encoder_settings.cpp:313-314);
  frame rate = preferred_refresh_rate / fps_divider, or highest available rate when automatic
  (S: wivrn_session.cpp:491-493, 515-519); bitrate = settings.bitrate_bps (:515-516).
- wivrn+tcp:// URI: only scheme, host, port and PIN (password part) are parsed
  (S: client/application.cpp:1621-1640). No query parameters, no intent extras.
- Server config.json keys read by 26.11 (S: server/driver/configuration.cpp:157-235): grip-surface, encoder
  (encoder/codec/options/device), application, hid-forwarding, debug-gui, use-steamvr-lh,
  lh-max-extrapolation, lh-stick-deadzone, bit-depth, tcp-only, port, hostname, publish-service,
  openvr-compat-path.  NO bitrate / scale / refresh key.
- Installed config: {"debug-gui":false,"encoder":{"codec":"h264","encoder":"vaapi"},"hid-forwarding":false,
  "lh-stick-deadzone":0.0,"tcp-only":true,"use-steamvr-lh":false}

(sections 3-5, metric ranking, harness description: see below once written)
