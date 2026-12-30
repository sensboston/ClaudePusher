# ClaudePusher

Push external notifications into a running [Claude Code](https://claude.ai/code) CLI session on Windows — without any server, proxy, or tmux.

## What it does

ClaudePusher is a lightweight Windows tray app that monitors a Telegram bot for incoming messages and silently injects them into an active Claude Code terminal using the Windows `PostMessage` API (`WM_CHAR`). Claude Code receives the text as if you typed it, and sends replies back via a named pipe.

Supports text messages, photos, and file attachments, and gives Claude Code [screenshots and pictures](#screenshots-and-pictures) in two clicks. No server. No API middleware. No Linux/tmux dependency. Just .NET 4.8 and a Telegram bot token.

## How it works

```
Telegram message → ClaudePusher polls bot API (every 5s)
                 → injects "[T] <message>\n" into Claude Code window via WM_CHAR
                 → Claude processes the message and writes reply to named pipe
                 → ClaudePusher reads pipe, sends reply to Telegram
```

Unlike similar projects ([claude-code-telegram](https://github.com/RichardAtCT/claude-code-telegram), [claudegram](https://claudegram.com/)) that rely on `tmux send-keys` (Linux/Mac only), ClaudePusher uses the native Windows message API — works with any terminal emulator (Windows Terminal, mintty, ConEmu).

## Tray menu

Right-click the tray icon to access:

- **Start with Windows** — toggle autostart (reads/writes the registry)
- **Window list** — every Claude Code window found is listed with a check box;
  checked = injection enabled, unchecked = skipped. A click on the box only changes it: the menu
  stays open and the focus stays where it was. A click on the name switches to that window.
- **Send Screenshot** — sends the picture from the clipboard, see [below](#screenshots-and-pictures)
- **Encoding** — submenu to select the ANSI code page used for `WM_CHAR` injection
  (CP1251 Cyrillic by default). Selection is saved to `config.json` automatically.
- **Exit**

Multiple Claude Code sessions are supported simultaneously.

## Screenshots and pictures

A console takes only text, so showing Claude Code a picture usually means saving it and typing its path. Two easier ways:

- **From this computer**: take a screenshot (`PrtScr`, `Win+Shift+S`) or copy any picture, then choose
  **Send Screenshot** in the tray menu. The menu item is there when Telegram is enabled.
- **From the phone**: send a photo or a file to the bot, with a caption if you like.

ClaudePusher saves the picture to `inbox_media/` and types `[photo: <path>]` into every session checked in the tray menu;
Claude Code opens the file by itself.

## Requirements

- Windows 10 or later
- .NET Framework 4.8 (pre-installed on Windows 10+)
- A running `claude.exe` session in a terminal window titled **"Claude Code"**
- A Telegram bot token (see [Setup](#setup))

## Setup

### 1. Create a Telegram bot

1. Open Telegram, find **@BotFather**
2. Send `/newbot`, follow the prompts
3. Copy the bot token (format: `123456789:AAxxxxxx...`)
4. Send any message to your new bot, then open:
   `https://api.telegram.org/bot<TOKEN>/getUpdates`
5. Find your `chat_id` in the response (`"chat":{"id": 123456789}`)

### 2. Configure ClaudePusher

Copy `config.example.json` to `config.json` **in the same folder as `ClaudePusher.exe`** and fill in your values:

```json
{
  "tg_token": "123456789:AAxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
  "chat_id": "123456789",
  "poll_interval_ms": 5000,
  "question_interval_hours": 4,
  "window_title": "Claude Code",
  "idle_threshold_minutes": 3,
  "encoding": "CP1251  Cyrillic"
}
```

The runtime config file (`config.json`) lives next to the executable — no AppData, no registry (except optional autostart).

### 3. Compile

```powershell
powershell -ExecutionPolicy Bypass -File compile.ps1
```

`compile.ps1` needs the C# compiler of Visual Studio 2022 and two folders next to this one:

- `TinyAsr.NET` - a clone of [TinyAsr.NET](https://github.com/sensboston/TinyAsr.NET) with
  `en-ru-uk.tzf.gz` and `silero_vad.onnx.gz` in its `models` folder; both are built into the exe
- System.Numerics.Vectors 4.5.0 in the NuGet cache, also built into the exe:
  `dotnet build ..\TinyAsr.NET\src\TinyAsr.NET -p:VectorT=true` downloads it
- `VoicePusher\mp3sharp_src` - the sources of [MP3Sharp](https://github.com/ZaneDubya/MP3Sharp)

### 4. Run

```
ClaudePusher.exe
```

Runs as a tray icon. Right-click → **Exit** to stop.

Optional: add to Windows startup via tray menu, or from command line:
```
ClaudePusher.exe --autostart
```

## Voice (optional)

With **Enable Voice** on, ClaudePusher listens to the microphone and injects what you say as `[V] <text>`.
Settings → Voice selects how speech is recognized:

- **Local (offline)**, the default: [TinyAsr.NET](https://github.com/sensboston/TinyAsr.NET), built into the exe.
  Russian and English; no API key, and the audio never leaves the computer.
- **OpenAI Whisper**: the audio of each phrase is sent to OpenAI; needs an API key.

If there is no microphone to turn on, a Windows notification says so and the microphone stays off.

If local recognition fails, the error is shown in the tray tooltip; nothing is sent to OpenAI instead.
With the language on **Auto**, Russian and English are told apart for each piece of speech between pauses.
A single short word can be taken for the wrong language; choose the language if you speak only one.

With **Type words while I speak** on (local recognition only), words appear in the input line a few seconds after they
are said, and the line is sent when you stop. They go to one session, the active window if it is one of them; the
other enabled sessions get the finished phrase. Do not type in that window while speaking: the texts would mix.

In `config.json` this is `voice.stt_engine` (`local` or `whisper`), `voice.language` (empty, `ru` or `en`) and
`voice.live_typing`.

Text is typed into the console one character at a time. If characters ever get lost, raise **Typing delay** in
Settings → General (`general.typing_delay_ms`).

## Local notifications (optional)

A trusted local program (for example a browser extension that watches a page) can ask ClaudePusher to
inject one of a fixed set of lines into Claude Code. It sends only an event code; the text comes from
`config.json`, so a caller can never inject free text.

```json
"notify": {
  "port": 48765,
  "token": "<random secret, 16+ characters>",
  "allowed_origin": "chrome-extension://<extension id>",
  "events": { "build_done": "[N] build finished", "needs_login": "[N] please log in" }
}
```

Request: `POST http://127.0.0.1:<port>/notify?event=<code>` with header `X-Notify-Token: <token>`.
The listener binds to 127.0.0.1 only; a wrong token or origin gets 403, an unknown code 400, and the
same event is not injected twice within 30 seconds. Leave the section out to disable the feature.

## Claude Code permissions

ClaudePusher communicates with Claude Code via a named pipe. For Claude to write to the pipe, it needs permission to run PowerShell from Bash.

### Minimum required permissions

Add to `~/.claude/settings.json`:

```json
{
  "permissions": {
    "allow": [
      "Bash(/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe:*)"
    ],
    "defaultMode": "ask"
  }
}
```

This is the minimum needed to send replies from Claude back to Telegram.


## Claude Code integration

Add this to your Claude Code instructions (`.claude/CLAUDE.md` or global `~/.claude/CLAUDE.md`):

```markdown
## Telegram — ClaudePusher

ClaudePusher injects incoming Telegram messages into this CLI session with the
prefix `[T] `. To send a reply back to Telegram, write to the named pipe
`\\.\pipe\claudepusher` using PowerShell:

    /c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -Command "
    \$p = New-Object System.IO.Pipes.NamedPipeClientStream('.', 'claudepusher', [System.IO.Pipes.PipeDirection]::Out)
    \$p.Connect(2000)
    \$w = New-Object System.IO.StreamWriter(\$p, [System.Text.Encoding]::UTF8)
    \$w.WriteLine('your reply text here')
    \$w.Flush()
    \$p.Dispose()
    "

Rules:
- Message arrives with prefix `[T] ` → reply via pipe AND answer in the console
  (same text, no changes).
- Message arrives without prefix → answer in the console only, do not use pipe.
- When you receive "ask something" → think of a question genuinely interesting
  to you or the user, send it via pipe. If nothing comes to mind, skip silently.
- A photo or file without a caption goes to every enabled session, so it may be
  meant for another one. If it clearly belongs to this session's work, handle it.
  If it does not, do not analyze it: answer in one line, e.g. "Not for me,
  skipping (oscilloscope screenshot)", so the user sees where it landed.
  A caption naming the session or topic decides.
```

## Project structure

```
ClaudePusher/
├── ClaudePusher.cs        # Main C# source
├── compile.ps1            # Build script
├── config.example.json    # Configuration template
└── README.md
```

## User activity detection

ClaudePusher monitors keyboard and mouse idle time using the Windows `GetLastInputInfo` API. When the user has been away for longer than `idle_threshold_minutes` (default: 3), it injects a notification into Claude Code:

```
[T] user away
```

This lets Claude Code adjust its behavior based on whether the user is present — for example, deferring long responses or sending a status update to Telegram.

The threshold is configurable via `idle_threshold_minutes` in `config.json`.

## Attachments

When a photo or file is sent to the bot, ClaudePusher downloads it automatically and injects a path reference into Claude Code:

```
[T] [photo: D:\...\inbox_media\20260302_084419.jpg]
[T] [file: D:\...\inbox_media\20260302_091200.pdf]
```

Downloaded files are saved to the `inbox_media/` folder next to `ClaudePusher.exe`. Claude Code can then read and process them using its built-in file tools.

With several sessions enabled, an attachment reaches all of them. Add a caption that names the session or the topic, or rely on the rule in [Claude Code integration](#claude-code-integration): a session that sees an unrelated picture skips it with a one-line note.

## Extending

ClaudePusher is not limited to Telegram. The injection mechanism (`WM_CHAR` via `PostMessage`) works for any trigger source — GitHub webhooks, email, local events, scheduled tasks. Replace or extend the `PollLoop` in `ClaudePusher.cs`.

## License

MIT. The speech model and libraries inside the exe have their own licenses: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
