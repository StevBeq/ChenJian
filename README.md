<div align="center">

<img src="assets/logo/chenjian_logo.png" width="116" alt="ChenJian Logo" />

# ChenJian · 陈笺

**Zero-Knowledge Notes & Independent Account Vault for Android and Windows**

[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.14+-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-1F3D3A?style=flat-square)](#installation)
[![Encryption](https://img.shields.io/badge/Vault-AES--256--GCM-B53D2A?style=flat-square)](#security--sync-architecture)

</div>

---

**ChenJian** (*Chen* 陈 = arrange/organize, *Jian* 笺 = note paper) combines an **instant everyday note-taker** with an **isolated credential & API key vault** in a single adaptive codebase. Everyday notes open immediately without friction, while logins, bank PINs, and developer keys stay protected behind client-side zero-knowledge encryption with offline brand icons.

## Features

| Space | Capabilities |
| :--- | :--- |
| **Notes Space** | Opens instantly without lock barriers • Clean distraction-free editor + formatted reading mode (headings, quotes, highlights, copyable code blocks) • Interactive checklists with sub-items and auto-sorting completed tasks • Folders, `#tags`, pinning, archive, 30-day trash recovery, local revision history, and optional per-note encryption lock. |
| **Account Vault** | Biometric (Fingerprint / Face / Windows Hello) & Master PIN gate • **35+ Offline Vector Brand Logos** (Google, social platforms, Indonesian banks & e-wallets, cloud/AI providers) + custom image upload • Group-by-Brand view • 3 structured templates: **General Account**, **Bank & E-Wallet** (separate Transaction PIN), and **API & Secret Key** (environment & expiration date) • Bidirectional **"Login Via"** SSO relations • Built-in **2FA TOTP Authenticator** & Recovery Codes tracker. |
| **Sync & Backup** | Automatic **Google Drive (`appDataFolder`)** sync using *Hybrid Logical Clocks (HLC)* for conflict-free multi-device merging • Portable 1-file **`.cjvault`** encrypted export & import. |

---

## Security & Sync Architecture

- **Local-First SQLite (`WAL Mode`):** Every read/write hits the local SQLite database immediately—works 100% offline.
- **Zero-Knowledge E2EE:** Account records and locked notes are encrypted on-device with `AES-256-GCM` using a 256-bit Data Encryption Key (DEK) wrapped by `PBKDF2-HMAC-SHA256` (120,000 iterations). Google Drive only ever receives encrypted blobs.
- **OS-Level Protections:** Blocks screenshots & screen capture inside the Vault (`FLAG_SECURE` on Android, `WDA_EXCLUDEFROMCAPTURE` on Windows), auto-locks on background switch, and clears copied secrets from the clipboard after 30 seconds.

---

## Installation

### Option 1: Download Pre-built Releases (Recommended for Users)
Download the latest installer/package from the **[GitHub Releases](https://github.com/StevBeq/ChenJian/releases)** page:
- **Android:** Download `ChenJian-v1.0.0-android.apk` and install it on your phone (enable *Install from unknown sources* if prompted).
- **Windows:** Download `ChenJian-v1.0.0-windows-x64.zip`, extract the folder, and run `chenjian.exe`.

> **Note:** All offline features (Notes, Checklists, Account Vault, Brand Logos, `.cjvault` Backup) work immediately out of the box without any extra configuration. Google Drive Auto-Sync in pre-built releases works only if OAuth credentials were bundled at build time; otherwise, use `.cjvault` backup or follow the self-setup guide below.

---

### Option 2: Build from Source & Configure Google Drive Sync

#### 1. Prerequisites
- **Flutter SDK** `>= 3.50.0` (Dart `>= 3.14.0`)
- **Windows:** Visual Studio Build Tools (*Desktop development with C++*) and **Windows Developer Mode** enabled (`start ms-settings:developers`)
- **Android:** Android SDK 34+ and JDK (`keytool` included with Android Studio)

#### 2. Step-by-Step Google Drive Sync Setup (Google Cloud Console)
If you want automatic cross-device sync between your own Android phone and Windows PC using your personal Google Drive (`drive.appdata` hidden folder):

1. **Create a Project & Enable Drive API:**
   - Open [Google Cloud Console](https://console.cloud.google.com/) and create a new project (e.g., `ChenJian`).
   - Go to **APIs & Services → Library**, search for **Google Drive API**, and click **Enable**.
2. **Set Up Consent Screen (`Google Auth Platform`):**
   - Go to **APIs & Services → OAuth consent screen** (*Google Auth Platform*) → click **Get started**.
   - Fill in **App name** (`ChenJian`) and your email → choose **External** → finish creation.
   - Under **Audience → Test users**, click **+ Add users** and add your personal Gmail address.
   - Under **Data Access → Add or remove scopes**, manually paste and save:
     ```text
     https://www.googleapis.com/auth/drive.appdata
     ```
3. **Create 3 OAuth 2.0 Client IDs (`Clients → + Create client`):**
   - **Desktop app (for Windows):** Choose *Desktop app* → copy the **Client ID** and **Client Secret**.
   - **Android (for Mobile):** Choose *Android* → set Package name to `com.nhqme.chenjian` → paste your keystore's **SHA-1** fingerprint.
     - *How to get your debug SHA-1 on Windows:*
       ```powershell
       & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android | Select-String "SHA1:"
       ```
   - **Web application (required by `google_sign_in` v7+ on Android):** Choose *Web application* (leave URLs blank) → copy its **Client ID**.
4. **Add Your Credentials Locally:**
   - Copy the template file:
     ```bash
     cp assets/config/oauth.example.json assets/config/oauth.local.json
     ```
   - Open `assets/config/oauth.local.json` (git-ignored) and paste your 4 values:
     ```json
     {
       "desktopClientId": "YOUR_DESKTOP_CLIENT_ID.apps.googleusercontent.com",
       "desktopClientSecret": "YOUR_DESKTOP_CLIENT_SECRET",
       "androidClientId": "YOUR_ANDROID_CLIENT_ID.apps.googleusercontent.com",
       "webClientId": "YOUR_WEB_CLIENT_ID.apps.googleusercontent.com"
     }
     ```

#### 3. Run, Test & Build Commands

```bash
# Install dependencies
flutter pub get

# Run unit tests (AES-256-GCM, TOTP, HLC, SQLite LWW merge)
flutter test

# Run or build for Windows Desktop
flutter run -d windows
flutter build windows --release

# Run or build for Android
flutter run -d android
flutter build apk --release
```

---

## Keyboard Shortcuts (Windows Desktop)

| Shortcut | Action |
| :--- | :--- |
| `Ctrl + N` | New text note |
| `Ctrl + Shift + N` | New checklist note |
| `Ctrl + L` | Lock Account Vault immediately |
| `Ctrl + 1 / 2 / 3` | Switch tabs (`Notes` / `Account Vault` / `Settings`) |

## Project Structure

```text
lib/
├── config/       # Local OAuth credential loader
├── core/         # AES-256-GCM crypto, TOTP, HLC, offline brand SVGs, OS security
├── data/         # SQLite (WAL) local storage & HLC conflict resolution
├── models/       # Note, Checklist, Account, Finance, and API Key data models
├── state/        # Reactive state & sync orchestration
├── sync/         # Google Drive appDataFolder E2EE sync engine
└── ui/           # Adaptive shell (Mobile & Split-Pane Desktop), theme, editor, vault
```
