# Clipboard
Local clipboard manager for Windows with system tray integration and a dashboard.

**Built with: Rust & Flutter**

> This is a vibe-coded project, built entirely with AI assistance. I handled the design, while the logic was AI-generated and refined through iterative prompting. Use it or fork it.

I haven't shared the binary files with this repo, especially because it is vibe-coded. If you need it, please clone it and run the build commands.

#### Features
- Stays in the system tray with minimal memory usage; one click to open the dashboard.
- Text clips persist until cleared. Screenshots are lost on quit (not window close), but pinned items stay until manually cleared.
- Auto-detects and tags folder paths, URLs, code, commands, passwords, and similar content.
- Basic syntax highlighting for code clips.
- Merge multiple clips into one.
- Export selected clips as a .txt file, or pin, save, copy, delete or assign tags to them.
- Edit clips.
- UI level masking for auto-detected sensitive content (not encrypted, display only).
- Sort and filter to manage your clip feed.
- Manually add clips or import from .txt or .md files.
- Toggle the app on - check tray icon `right click` options.
- `Left click` the tray icon for app UI.
- Instantly clear all unpinned clips from the feed.
- Closing the window will only close Flutter UI, and won't quit the entire app; it minimizes the service to the tray and runs as a background process. Last checked, it uses under 10 MB of RAM.

## Requirements & Setup

Clone `git clone https://github.com/romiojoseph/clipboard.git`

### Rust & Cargo
- **Installation**:
  1. Download and run `rustup-init.exe` from [rustup.rs](https://rustup.rs/).
  2. A terminal window will open. Select option `1) Proceed with installation (default)`.
  3. Close and reopen your terminal/IDE to apply the new system environment variables.
- **Verification**: Verify that the compiler and build system are ready:
  ```bash
  rustc --version
  cargo --version
  ```

## Development
Run the development environment. This starts the Vite dev server for the frontend on port 1950 and compiles/runs the Rust backend on port 1947:
   ```powershell
   .\dev-rust.ps1
   ```
Then start the debug of Flutter UI via IDE.

## Production Build
You can build the production-ready executable using the helper script:

```powershell
.\build.ps1
```

The final compiled binary is generated at: `.\bin\clipboard.exe`

Now `cd flutter` and then build for Windows using the command `flutter build windows --release`. Output will be saved at `build\windows\x64\runner\Release`

This is a small, portable app. Opening it will create a `clipboard.db` file in the same directory as the exe. This is your source of truth. Deleting it will result in data loss, so make sure to back it up occasionally.

#### Note

The Rust daemon runs a local HTTP server on `127.0.0.1:1947`. A few things worth knowing:

- All API endpoints require an `x-app-token` header. The token is generated on first run using the OS cryptographic random source and stored in `clipboard.db`. Without it, every request returns `401`.
- CORS is locked to `127.0.0.1:1947` and `localhost:1947` only.
- The database is **not encrypted**. Clipboard content (including anything auto-tagged as Passwords) is stored in plaintext SQLite. If you share your machine or sync your files, keep that in mind.
- Sensitive clips (tokens, API keys, private keys, passphrases) are auto-detected and masked in the UI — but they are still saved to the database. Masking is display-only.

To get your token for manual API testing:
```powershell
sqlite3 .\bin\clipboard.db "SELECT value FROM settings WHERE key='app_token';"
```

*Run `cargo clean` to clean up the target/ directory*

*Binary is compressed with [UPX](https://github.com/upx/upx/releases/tag/v5.2.0).*