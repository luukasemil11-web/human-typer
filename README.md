# Human Typer

Paste text, press **Start**, click into a Google Doc (or anything else) during the countdown, and it gets typed out like a person would: varying speed, pauses after sentences, and the occasional typo that gets backspaced and fixed.

## Windows (no Python needed)

1. Go to **Releases → Human Typer (latest build)** and download `HumanTyper-windows.zip`.
2. Right-click it → **Extract All**, then double-click `HumanTyper.exe` in the extracted folder. Windows may say *"Windows protected your PC"* because the app isn't signed — click **More info → Run anyway**.

The Windows app is written in C# (source in [`windows/`](windows/)) against .NET Framework 4.8, which comes with every Windows 10/11 PC, so the `.exe` is tiny and needs nothing installed. GitHub Actions builds it on every push to `main`.

## Mac (no Python needed)

Open **Terminal**, paste this and press Return:

```bash
curl -fsSL https://raw.githubusercontent.com/luukasemil11-web/human-typer/main/install-mac.sh | bash
```

It downloads the latest Human Typer into **Applications** and opens it — no "Open Anyway" step. Run it again any time to update.

The first time you press **Start**, macOS asks to let Human Typer control your computer: turn it on under **System Settings → Privacy & Security → Accessibility**, then press **Start** again.

<details>
<summary>Prefer to download the zip yourself?</summary>

Download `HumanTyper-mac.zip` from **Releases → Human Typer (latest build)**, unzip it and drag **Human Typer** into **Applications**. Because the app isn't signed with a paid Apple developer ID, macOS will say it can't verify it the first time — click **Done**, then **System Settings → Privacy & Security → Open Anyway**.
</details>

The Mac app is native Swift (source in [`mac/`](mac/)), works on Apple Silicon and Intel Macs running macOS 11 or later, and is built by GitHub Actions on every push to `main`. To build it yourself: `mac/build.sh`.

## Pausing, resuming and stopping

- **Your hotkey** pauses — press it again to carry on from the exact same spot. It's **Cmd+Shift+9** (Mac) / **Ctrl+Shift+9** (Windows) until you pick another with **Change…** next to it. It needs Cmd/Ctrl/Option/Alt, or can be an F-key on its own.
- **Esc** and moving the mouse into the **top-left corner** also pause (untick *Esc also pauses* if you need Esc in your doc).
- **Resume** resumes too, after a 3-second countdown so you can click back into the doc.
- **Stop** ends the run completely.

While you hold Cmd/Ctrl/Option/Alt the typer waits, so its letters never turn into shortcuts.

## Settings

| Slider | What it does |
| --- | --- |
| Speed (WPM) | Average typing speed; each keystroke varies around it |
| Typos | How often it hits a neighbouring key and corrects it |
| Thinking pauses | How often it stops for a few seconds after a sentence |
| Countdown | Seconds you get to click into the doc after pressing Start |
