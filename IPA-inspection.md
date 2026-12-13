# RBC 27 iOS 1.0.0 inspection

The submitted IPA is a 1,675,428-byte Capacitor launcher. Its SHA-256 digest matches the iOS file on the developer’s [1.0.0 release](https://github.com/TheFloridaMan7/rbc27-releases/releases/tag/app-v1.0.0).

```text
02a99d9dddba9828bbef8c47e7f5f516a841829b213d65a9fb198925eb501923
```

## What runs where

| Evidence in Payload/App.app | Finding |
| --- | --- |
| Info.plist and App | Version 1.0.0, build 3, iOS 15 or later. The executable references AppDelegate.swift and SceneDelegate.swift and links Capacitor and Cordova. |
| capacitor.config.json | Configures the mobile web container, file transfer and filesystem plugins. |
| public/index.html | A 562-byte startup page loads the menu, app helpers and updater. |
| public/updater.js, lines 42–120 | Retrieves the web build and stadiums, writes a local startup page and points the Capacitor WebView at the local game directory. |
| public/updater.js, lines 135–168 | Uses the installed version when offline. A first launch needs internet. This is code inspection, not a device test. |
| public/rbc27-app.js, lines 20–23 and 150 onward | Keeps game files under Library/NoCloud in the app container. Online play still uses the server. |
| public/ui-kit.js and public/app-screen.js | Describe the 480 by 270 stage, navy palette, stepped white borders and button behavior adapted for the Swift demo. |

## What the release omits

The [release repository](https://github.com/TheFloridaMan7/rbc27-releases/tree/app-v1.0.0) contained only a README at the release commit. Its GitHub source archives correspond to that commit. The IPA includes neither the Xcode project nor the football simulation.

At inspection, the [installation manifest](https://rbc27.pages.dev/app-manifest.json) for build `9b1d5859f936c699` listed 1,698 files totaling 647,354,270 bytes. Core files accounted for 71,943,799 bytes and 633 optional stadium packs accounted for 575,410,471 bytes. This version of the launcher requests both groups. The [build metadata](https://rbc27.pages.dev/beta/build-info.json) listed 148 JavaScript entries, including RetroBowl.js and separate modules for offense, defense, dynasty and online play. These lists can change with updates. No game packs were copied into this project.

A full native Swift port would require reimplementing the gameplay and drawing code. The most useful next input is a ZIP of the original editable game project, including the gameplay scripts and asset definitions. A web build may help identify individual features and formats, but it cannot recover the original Swift game source because this release runs the game in a web view. The underlying authoring engine could not be confirmed from the uploaded shell.
