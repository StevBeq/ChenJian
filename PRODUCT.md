# PRODUCT.md — ChenJian (陈笺)

## Product Identity
- **Name:** ChenJian (`陈笺` — *Menata Catatan*)
- **Package ID:** `com.nhqme.chenjian`
- **Platforms:** Android (Mobile) & Windows (Desktop) from a single adaptive Flutter 3.50 codebase.
- **Mode:** Operate & Read — precision, scanability, calm editorial restraint.

## Core Architecture ("1 App, 2 Independent Spaces")
1. **Ruang Catatan (Open Notes):** Zero-friction instant launch for everyday notes, checklists (auto-sorting completed items + subtasks), rich block formatting (headings, code blocks, quotes, callouts, formatting), folders, multi-tags, pin, archive, trash with restore, revision snapshots, and optional per-note lock.
2. **Ruang Akun (Locked Vault):** Biometric / Windows Hello + Master PIN gated vault with `FLAG_SECURE` screenshot protection, offline vector Brand Logo engine (global + Indonesian services + developer cloud providers), Group-by-Brand & Category filtering, structured presets (General Account, Bank/E-Wallet with separate Transaction PIN, Developer `API Key` & `Secret Key` with monospace & expiry), `"Login Via"` SSO account relations (with reverse linked-accounts view), built-in RFC 6238 2FA TOTP generator, Recovery Codes tracker, Custom Fields, Password Generator, and 30s auto-clearing sensitive clipboard.
3. **Sync & Backup:** Local-first SQLite + Hybrid Logical Clock (HLC) + Zero-Knowledge E2EE (`AES-256-GCM` + `PBKDF2-HMAC-SHA256`) auto-sync via Google Drive `appDataFolder`, plus portable `.cjvault` encrypted backup files.

## Visual Direction ("Washi Paper & Sumi Ink")
- **Light Palette:** Warm Paper `#F7F5F0` canvas, Crisp `#FFFFFF` sheets, `1px` `#E6E2D8` hair-borders, Charcoal `#181816` primary ink, Deep Pine/Indigo `#1E3A3A` primary action, Cinnabar Seal `#B53D2A` reserved strictly for security/pin accents.
- **Dark Palette:** Obsidian `#121312` canvas, Matte Slate `#1A1C1A` sheets, `1px` `#2A2D2A` borders, Warm Ivory `#F2EFE9` text, Soft Sage `#7FA99B` primary accent.
- **Bans:** No heavy drop shadows, no gradients, no emojis as UI icons, monospace reserved exclusively for credentials, keys, OTP digits, timestamps, and code blocks.
