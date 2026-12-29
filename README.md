<p align="center"><img src=".github/icon.png" width="128" alt="MAL Desktop icon"></p>

# MAL Desktop

[Português](README.pt-BR.md)

A native macOS menu bar app for your MyAnimeList list, with Liquid Glass and desktop widgets.

- See what you're watching, planning, and have finished, right from the menu bar.
- Mark episodes with **+1**, from the panel or straight from a desktop widget.
- Set status and score, add and remove anime, and search MyAnimeList.
- Get a hint when a new episode of something you're watching has aired.
- Open the anime on Crunchyroll with one click.
- Works in English and Portuguese, following your system language.

> Not affiliated with or endorsed by MyAnimeList.

## Requirements

- macOS 26 or later
- Xcode 26 or later, signed in with your Apple ID (Xcode → Settings → Accounts). A free Personal Team is enough.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Setup

### 1. Create a MyAnimeList Client ID

MyAnimeList requires every app that signs in to its API to have its own Client ID.

1. Go to [myanimelist.net/apiconfig](https://myanimelist.net/apiconfig) and click **Create ID**.
2. Set **App Type** to **other**.
3. Set **App Redirect URL** to `maldesktop://oauth/callback`.
4. Fill in the remaining fields, then copy the **Client ID**. MAL Desktop does not use the Client Secret.

### 2. Fill in your settings

```bash
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
```

Then edit `Config/Secrets.xcconfig`:

```
MAL_CLIENT_ID = <your Client ID>
DEVELOPMENT_TEAM = <your Team ID>
BUNDLE_ID_PREFIX = <a reverse-domain prefix of your own, e.g. com.yourname>
```

Your Team ID is in Xcode → Settings → Accounts → your team, or in the Signing section of any project. `Secrets.xcconfig` is ignored by git.

### 3. Build and install

```bash
./scripts/install.sh
```

This builds a Release version, copies it to `/Applications/MAL Desktop.app`, and opens it. Run it again after any code change.

The script signs the app with your Apple Development certificate and no provisioning profile. A free Apple account's profile expires after 7 days, and the app would stop opening. Without one, there's no 7-day limit. The certificate itself lasts a year. When it expires, run the development build below once, so Xcode makes a new one, then run the script again.

The development build below does use a profile, so with a free account it stops opening after 7 days until you build it again.

To build for development instead:

```bash
xcodegen generate
xcodebuild -project MALDesktop.xcodeproj -scheme MALDesktop -configuration Debug \
  -derivedDataPath build -allowProvisioningUpdates build
open "build/Build/Products/Debug/MAL Desktop.app"
```

To try the app without signing in, pass `--args -useSampleData YES` to `open`.

## Widgets

Right-click the desktop → **Edit Widgets** → **MAL Desktop** → **Watching**. Small, medium, and large sizes are available. The **+1** button works right on the widget. The widget doesn't hold your sign-in: it updates the list on screen right away, and the app sends the change to MyAnimeList. If the app is closed, the change is sent the next time it opens.

## Privacy

- Your MyAnimeList sign-in is stored in the macOS Keychain.
- Your list and cover images are cached in the app's group container (`~/Library/Group Containers/<TeamID>.dev.slocksert.maldesktop/`).
- The app talks only to MyAnimeList. To find the Crunchyroll link, it reads the anime's public page on myanimelist.net. If there's no link, it opens a Crunchyroll search.

## Tests

```bash
cd Packages/MALKit && swift test
```

## Project layout

- `App/MALDesktop`: the menu bar app (SwiftUI)
- `App/Widgets`: the WidgetKit extension
- `App/Shared`: translations shared by the app and the widgets
- `Packages/MALKit`: the API client, sync, cache, and labels, with tests
- `project.yml`: the XcodeGen project definition

## License

[MIT](LICENSE)
