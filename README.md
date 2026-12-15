# Local Setup Guide: Jitsi Meet + Excalidraw + TURN + JWT Auth

This repository contains the complete configuration to run a local, production-like instance of Jitsi Meet. It includes a custom Persistent Excalidraw whiteboard (backed by PostgreSQL), external TURN server routing (Coturn), and JWT-based authentication to manage room creation and user privileges.

Our custom infrastructure is pre-configured in the `docker-compose.override.yml` and Coturn configuration files included in this repository.

---

## LearnForge calls

Call-Manager configures the native Jitsi toolbar through `TOOLBAR_BUTTONS`.
The default includes microphone, camera, screen sharing, chat, raise hand,
reactions, participants, tile view, whiteboard and hangup. Jitsi chooses the
overflow layout. Keep `reactions` enabled for the built-in GIF picker.

The school owner controls GIFs for the whole school. LearnForge stores the
setting and passes it to Jitsi together with a public GIPHY SDK key when
enabled. Missing settings or a missing key leave GIFs off. Emoji reactions
still work. No separate picker is required. The setting controls the embedded
UI. It does not filter arbitrary chat messages.

The call service requires JWT authentication. Use the same issuer, signing
key and domain as the LearnForge API. Each production token must name one
conference and include these claims.

| Participant | `context.user.moderator` | `context.features.screen-sharing` |
| --- | --- | --- |
| Teacher or owner | `"true"` | `"true"` |
| Student | `"false"` | `"false"` until approval, then `"true"` on a fresh token |

Prosody verifies the room token before checking admission. Each new student
join requires a live teacher or owner session in that room, even with an
earlier token. Focus, recorder and hibernating sessions never count as a
teacher. The check covers new joins. It does not expel existing occupants
or block a resumed XMPP stream. LearnForge handles waiting and re-entry.

Compose mounts the admission module read-only and enables it alongside
`token_affiliation`. Keep both modules available on the selected Jitsi image.
If another Compose stack runs these services, carry over the same mount and
service environment from [docker-compose.yml](docker-compose.yml). Do not
enable automatic owner grants. Verify both modules loaded before serving calls.

Run `lua5.4 tests/teacher_admission.lua` from the repository root for the
simulated sessions. In an approved test environment, try the same student
link before a teacher arrives, during the call, and after the last teacher
leaves. Only the middle attempt should succeed. Check the school toggle in
Reactions and reconnect with the approved student token to test sharing.

## ⚙️ Prerequisites
Before starting, ensure you have the following installed on your machine:
* **Docker Desktop:** Ensure it is running. *(Windows Users: Make sure the "Use WSL 2 based engine" option is enabled in Docker settings).*
* **Git Bash:** *(Windows Users only)* You must use Git Bash to run the password generation scripts. Standard Command Prompt or PowerShell will not work.

---

## 🚀 Step-by-Step Setup

### 1. Clone the Repository
Open your terminal (or Git Bash) and clone this repository to your local machine:
```bash
git clone <your-repository-url>
cd <your-repository-folder>
```
### 2. Generate Jitsi Security Passwords
Jitsi requires secure internal passwords for its microservices to talk to each other. We use Jitsi's provided script to generate these locally.
```bash
cp env.example .env
./gen-passwords.sh
```
### 3. Configure Your .env File
You need to make edits to your newly created .env file to enable all of our custom features. Open the .env file in your preferred text editor.

#### A. Set your Local URL:
Find the PUBLIC_URL variable (usually near the top) and set it to localhost:
```
PUBLIC_URL=https://localhost:8443
```
#### B. Append Advanced Configurations:
Scroll to the very bottom of the .env file and append the following configuration blocks. These variables are required for the whiteboard, TURN server, and Auth to initialize correctly:
```
# ==========================================
# CUSTOM JITSI INFRASTRUCTURE CONFIGURATION
# ==========================================

# --- 1. WHITEBOARD & DATABASE CONFIGURATION ---
ENABLE_WHITEBOARD=1
WHITEBOARD_COLLAB_SERVER_PUBLIC_URL=http://localhost:8080
EXCALIDRAW_DB_USER=excalidraw_user
EXCALIDRAW_DB_PASS=local_dev_password_123

# --- 2. EXTERNAL TURN SERVER (COTURN) ---
TURN_HOST=learnforge.com 
TURN_PORT=3478
TURNS_PORT=5349
TURN_TRANSPORT=tcp 
TURN_CREDENTIALS=your_super_secure_auth_secret_here

# --- 3. JWT AUTHENTICATION ---
ENABLE_AUTH=1
AUTH_TYPE=jwt
JWT_APP_ID=learnforge_local_dev
JWT_APP_SECRET=local_dev_jwt_secret_999
```
### 4. Spin Up the Stack
We have two Docker stacks to run: the Coturn server and the Jitsi/Excalidraw stack.

#### A. Start Coturn:
Navigate to the coturn server and run this command in yout terminal:

```bash
docker compose up -d coturn
```
#### B. Start Jitsi & Excalidraw:
From your main Jitsi directory, run:

```bash
docker compose up -d
```
Note: Wait about 60–90 seconds for the database to initialize and Jitsi's services to handshake.

### 🔑 How to Test (Generating a Local JWT)
Because we enabled JWT Authentication, you can no longer simply visit localhost:8443 and type a room name to join as a moderator. You need a token.

For local testing, you can manually generate a token using jwt.io:

1. Go to jwt.io.

2. In the Algorithm dropdown, ensure HS256 is selected.

3. In the Payload (Data) section, paste this JSON test payload:

```json
{
  "aud": "learnforge_local_dev",
  "iss": "learnforge_local_dev",
  "sub": "meet.jitsi",
  "room": "*",
  "context": {
    "user": {
      "name": "Local Developer",
      "email": "dev@learnforge.com",
      "moderator": "true"
    },
    "features": {
      "screen-sharing": "true"
    }
  }
}
```
4. In the Verify Signature section, enter the secret from your .env file: local_dev_jwt_secret_999.

5. Copy the generated encoded token from the left panel.

### Joining the Room
To join your local meeting as an authenticated moderator, append the token to your URL like this:
```
https://localhost:8443/MyTestRoom?jwt=<PASTE_YOUR_TOKEN_HERE>
```
🛑 Shutting Down
To stop the servers and free up your system resources, run:

```bash
docker compose down
```
(Note: Running docker compose down will keep your Docker volumes intact. Your whiteboard drawings will still be there the next time you spin the stack up).

## Port 8080 Conflict Note

The Excalidraw backend is exposed on host port `8080`. JVB's Colibri REST port also defaults to host `8080`, so local startup can fail with:

```text
Bind for 0.0.0.0:8080 failed: port is already allocated
```

Set this in `.env` to move JVB's host Colibri REST port to `8081`:

```dotenv
JVB_COLIBRI_PORT=8081
```

You can also use a temporary shell override instead of changing `.env`:

PowerShell:

```powershell
$env:JVB_COLIBRI_PORT='8081'
docker compose up -d
```

Git Bash:

```bash
JVB_COLIBRI_PORT=8081 docker compose up -d
```

This keeps Excalidraw available at `http://localhost:8080` and exposes JVB Colibri REST at `127.0.0.1:8081`.
