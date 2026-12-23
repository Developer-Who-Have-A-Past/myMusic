# myMusic

Music player and audio editor for Android and Windows, built with Flutter.

## Features
- Scans the device for audio; add folders or files
- Playlists and favourites
- Remembers added folders, last queue and position
- Album art, artist and album names
- Sort by name or date; group by artist, album or folder
- Search, shuffle, repeat, seek
- Share the current song from the player controls
- Sleep timer, equalizer, voice recording, rename and delete
- "Open with myMusic" for audio files
- Background play with lock screen, notification and media key controls
- Editor: zoomable timeline, multiple splits, reorder, undo/redo, merge
- Mix background music or a voiceover; set a clip as ringtone (Android)
- Effects: speed, volume, fade in/out, reverse, normalize, noise reduction, remove silence
- Export to MP3, M4A, WAV, FLAC, OGG, Opus

Edited files are saved in `Music/myMusic`. Originals are never changed.

## Build with GitHub Actions
1. Create a GitHub repository and upload these files, including the `.github` folder.
2. Open the **Actions** tab and wait for the **Build** workflow.
3. Download `myMusic-Android` and `myMusic-Windows` from the run.
4. Every push to `main` publishes a release. The Android app offers newer releases when opened (the repository must be public).

Add the `KEYSTORE_BASE64` and `KEYSTORE_PASSWORD` repository secrets before the first build.

With Git:

    git init -b main
    git add .
    git commit -m "myMusic 1.0"
    git remote add origin https://github.com/YOUR_USERNAME/music-studio.git
    git push -u origin main

## Known limits
- MIDI and DRM-protected files are not supported
- Preview plays speed and volume (up to 100%) only; other effects apply on export
- The APK is signed with your own key from GitHub Secrets; keep a backup of it

## License
Uses the GPL build of FFmpeg, so release this project under GPL-3.0.

## Project structure

    assets/            app logo
    lib/
      main.dart        startup
      app/             colours and themes
      core/            playback, library, storage, FFmpeg commands
      screens/         home, tabs, player, queue, editor, menus
      widgets/         cover art, track list, A-Z list, mini player
    tool/              Android setup, native code, app icons
