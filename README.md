# Human Typer

Paste text, press **Start**, click into a Google Doc (or anything else) during the countdown, and it gets typed out like a person would: varying speed, pauses after sentences, and the occasional typo that gets backspaced and fixed.

## Windows (no Python needed)

1. Go to **Releases → Human Typer (latest build)** and download `HumanTyper-windows.zip`.
2. Right-click it → **Extract All**, then double-click `HumanTyper.exe` in the extracted folder. Windows may say *"Windows protected your PC"* because the app isn't signed — click **More info → Run anyway**.

The Windows app is written in C# (source in [`windows/`](windows/)) against .NET Framework 4.8, which comes with every Windows 10/11 PC, so the `.exe` is tiny and needs nothing installed. GitHub Actions builds it on every push to `main`.

## Mac (no Python needed)

1. Go to **Releases → Human Typer (latest build)** and download `HumanTyper-mac.zip`.
2. Double-click the zip to unzip it, then drag **Human Typer** into your **Applications** folder.
3. Open it. Because the app isn't signed with a paid Apple developer ID, macOS will say it can't verify the app — click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
4. The first time you press **Start**, macOS asks to let Human Typer control your computer: turn it on under **Privacy & Security → Accessibility**, then press **Start** again.

The Mac app is native Swift (source in [`mac/`](mac/)), works on Apple Silicon and Intel Macs running macOS 11 or later, and is built by GitHub Actions on every push to `main`. To build it yourself: `mac/build.sh`.

## Stopping it

- **Cmd+Shift+9** (Mac) / **Ctrl+Shift+9** (Windows), or **Esc**
- The **Stop** button
- Move the mouse into the **top-left corner** of the screen

While you hold Cmd/Ctrl/Option/Alt the typer waits, so its letters never turn into shortcuts.

## Settings

| Slider | What it does |
| --- | --- |
| Speed (WPM) | Average typing speed; each keystroke varies around it |
| Typos | How often it hits a neighbouring key and corrects it |
| Thinking pauses | How often it stops for a few seconds after a sentence |
| Countdown | Seconds you get to click into the doc after pressing Start |
