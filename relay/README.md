# RESET NIGHT private Internet rooms (candidate only)

The Godot client uses the MultiplayerPeerExtension adapter over a trusted TLS WebSocket endpoint. Existing single-player and bots remain intact. There is no local-IP entry or Wi-Fi-only mode exposed to players.

## Development

Python 3.11+ and `pip install -r relay/requirements.txt`. Run `python relay/reset_night_relay.py`; local listener defaults to 127.0.0.1:8765. The protocol test is `python tests/test_relay.py` with the test server running (see script for URL). The Godot integration test is `godot --headless --path godot -s scripts/validate_online_coop.gd` launched in separate processes with distinct user data directories (see script flags). The loopback development URL is accepted only when RN_TEST=1. Do not place any deploy secrets in the client.

## Deployment — not yet public

Use only an existing, owner-approved free relay endpoint that supports WebSocket upgrades; route `/reset-night` to this server process. A shared service should leave other application routes untouched. Supply RN_RELAY_BIND (0.0.0.0 only behind the authorized proxy/container) and PORT. TLS termination and certificate renewal belong to the authorized proxy. Configure the Godot project setting `network/reset_night/relay_url` with the verified `wss://<owner-host>/reset-night` URL. No hosted service, account, domain, payment, or credential is provisioned by this source change.

Each room has a random 10-character invitation code. Members receive unguessable session-specific resume tokens, remaining in memory only. Server assigns player IDs, limits rooms to four members, enforces host-only lock/removal, caps packet size/rate and room count, does not list rooms publicly, and grants a 30-second reconnect grace. A relay restart destroys in-memory rooms; this is an ephemeral private match service, not a persistent account or production availability guarantee. Production readiness requires verifying public TLS, abuse/rate/resource limits, independent Internet clients and device behavior. Free hosts may sleep or cap traffic, so availability at zero cost is not guaranteed. An empty configured endpoint reports that the online service is not configured, rather than pretending an Internet match works.
