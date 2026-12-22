# OpenFiles

![macOS](https://img.shields.io/badge/macOS-26%2B-000000.svg?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-6.4.2-FA7343.svg?logo=swift&logoColor=white)
![AppKit](https://img.shields.io/badge/UI-AppKit-1f6feb.svg)
![Version](https://img.shields.io/badge/Version-1.0.0-success.svg)
![License](https://img.shields.io/badge/License-Source--available-blue.svg)

A native Windows 10-style File Explorer for macOS. OpenFiles has File Explorer's ribbon, breadcrumb address bar, details list and status bar, with QuickPane built in as the navigation pane for your pinned folders. Sizes and spacing are measured from Windows 10 File Explorer screenshots, and everything is built from scratch in Swift and AppKit. With [OpenTaskbar](https://github.com/lso2/OpenTaskbar) installed too, your Mac has the Windows 10 taskbar and File Explorer. 100% free, no ads, no premium, just free.

![OpenFiles showing a Projects folder, with QuickPane groups and tabs in the navigation pane](screens/openfiles-quickpane.jpg)

## Summary

OpenFiles is Windows 10 File Explorer on your Mac, with:

- 🗂️ **Windows 10 File Explorer**: the ribbon, breadcrumb address bar, details list and status bar, rendered in Swift/AppKit
- 📌 **QuickPane built in**: groups, tabs and pinned folders in the navigation pane, with Places and This Mac below them
- 🔍 **Search**: the current folder, its subfolders, or the whole Mac through Spotlight, with kind, size and date filters
- 🖥️ **Native Swift package**: a single `OpenFiles.app` with no dependencies beyond the system frameworks
- 🧪 **Tested**: 147 tests in 37 suites, including a folder of 100,000 files and 500 MB copies
- 🔒 **Local only**: no network, no accounts, no telemetry. Settings are plain files in your home folder

## QuickPane

The navigation pane is QuickPane, ported from [QuickPane for Windows](https://github.com/lso2/QuickPane). From top to bottom it has your groups, then Places, then This Mac.

- **Groups and tabs**: a group is a set of pinned folders and files, and a group with more than one tab has a row of tabs
- **Pinning**: drag a folder or file onto a group's header or tab row, choose Add Folder… or Add File… in the header's menu, or click Pin to QuickPane on the ribbon
- **Right-click menus**: Rename, Edit Path, Move to Group, Move Up and Move Down on pins; New Tab, New Group, Add Folder, Add File and Delete Group on group headers; Rename Tab, Move Tab Left and Right, Make Tab Its Own Group and Delete Tab on tabs
- **Drag to reorder**: pins, tabs and groups, with a blue line where the item is placed. Dropping a group header on the middle of another merges the 2 groups, and dropping a tab on empty space makes it its own group
- **Places**: your home folder, Desktop, Documents, Downloads, Music, Pictures and Movies, each expandable into its folders
- **This Mac**: every mounted volume, each expandable into its folders
- **Stored as folders**: groups are folders, tabs are subfolders, and pins are Finder aliases in `~/Library/Application Support/OpenFiles/Groups`

![The navigation pane scrolled to Places and This Mac, next to a folder of photos](screens/openfiles-places.jpg)

## Ribbon

The ribbon has File Explorer's File menu and its Home, View and Search tabs. Double-clicking a tab, pressing ⌥⌘T or clicking the chevron at the right end of the tab row minimizes the ribbon to its tab row.

Home tab:

- **Clipboard**: Pin to QuickPane, Copy, Paste, Cut, Copy path, Paste alias
- **Organize**: Move to, Copy to, Delete, Rename
- **New**: New folder, New item
- **Open**: the selection's default app, or another app from the arrow's menu
- **Select**: Select all, Select none, Invert selection

View tab:

- **Panes**: Navigation pane
- **Current view**: Sort by, Size all columns to fit
- **Show/hide**: Item check boxes, File name extensions, Hidden items, Hide selected items

![The View tab with item check boxes on and 2 files checked](screens/openfiles-view-tab.jpg)

## Search

Typing in the search box searches the open folder and its subfolders after a 300 ms pause, and the Search tab appears with the results.

- **Location**: This Mac through Spotlight, Current folder, All subfolders
- **Refine**: Date modified, Kind and Size, written into the search box as filters such as `kind:=picture` or `size:large`
- **Options**: Recent searches, Advanced options for searching file contents, Open file location
- **Results**: a Folder column with each result's folder

![Search results for "logo" with the Search tab and the Folder column](screens/openfiles-search.jpg)

## File list and address bar

The details list has Name, Date modified, Type and Size columns, and the address bar has File Explorer's breadcrumb.

- **Sorting and columns**: click a header to sort, drag a header to move its column, and drag a divider to resize. The layout is saved for new windows
- **Rename**: click the name of a selected item again, press F2, or choose File › Rename
- **Selection box**: drag from the empty area below the last item
- **Breadcrumb**: click a folder to open it, or click a › to pick one of its subfolders. Click the empty part of the bar to type a path
- **Terminal**: type `cmd` or `terminal` in the address bar and press Return to open Terminal in the current folder
- **File operations**: copy, move, Trash, Delete Immediately, undo, a prompt for name conflicts, and a progress window for more than 20 items or anything over 1 second

## Open folders in OpenFiles

With 2 settings in the OpenFiles menu, folders opened elsewhere in macOS are shown in OpenFiles.

Use OpenFiles for Show in Finder:

1. Click **OpenFiles** in the menu bar
2. Choose **Use OpenFiles for Show in Finder**. A checkmark means Show in Finder in other apps opens OpenFiles

Use OpenFiles for All Folders:

1. Click **OpenFiles** in the menu bar
2. Choose **Use OpenFiles for All Folders**
3. When macOS asks about OpenFiles controlling Finder, click **Allow**
4. The item shows a checkmark. Use OpenFiles for Show in Finder is turned on with it, and OpenFiles is added to your Login Items

From then on, each new Finder window that shows a folder is closed after a moment, and its folder is opened in OpenFiles. Choosing the item again turns it off. In Finder, a selected folder can also be opened with **Finder › Services › Open in OpenFiles**.

## Download

Grab the latest release from the [Releases](https://github.com/lso2/OpenFiles/releases) page.

1. Download `OpenFiles.app.zip`
2. Unzip it and drag `OpenFiles.app` into your **Applications** folder
3. Open it from Spotlight or the Applications folder
4. The first time, macOS asks whether to open an app downloaded from the internet. Click **Open**
5. Allow access to Desktop, Documents and Downloads when macOS asks

## Requirements

- **macOS 26 or later** (Tahoe), on an Apple silicon or Intel Mac
- Building from source: Swift 6.2 tools or later. OpenFiles was last built with Xcode 27.2 and Swift 6.4.2

## Settings and data

Everything OpenFiles stores is in plain files in your home folder:

| Data | Location |
|---|---|
| Settings: pane width, columns and sort, ribbon, view options, search history | `~/Library/Application Support/OpenFiles/settings.json` |
| Pane state: open groups, shown tabs, open sections | `~/Library/Application Support/OpenFiles/uistate.txt` |
| Groups, tabs and pins | `~/Library/Application Support/OpenFiles/Groups/` |
| Diagnostic log | `~/Library/Application Support/OpenFiles/debug.log` |
| Window size and position | `~/Library/Preferences/com.plexpixel.openfiles.plist` |

### Privacy

- **No cloud sync**: everything is stored on your Mac
- **No accounts**: no login or registration
- **No telemetry**: no network requests are made
- **Readable formats**: JSON, plain text and Finder aliases you can inspect or back up
- **Permissions**: access to Desktop, Documents and Downloads when they are first opened, and Automation access to Finder for Use OpenFiles for All Folders

## Logs

Stream debug logs from the running app:

```sh
/usr/bin/log stream --predicate 'subsystem == "com.plexpixel.openfiles"' --level debug
```

The same lines are written to `debug.log` in the data folder.

## Building from source

For contributors or those who prefer to build locally:

```sh
git clone https://github.com/lso2/OpenFiles.git
cd OpenFiles
./scripts/bundle.sh
open ../OpenFiles.app
```

- `bundle.sh` builds the release binary and assembles `OpenFiles.app` beside the cloned OpenFiles folder, with LICENSE in its Resources folder
- The app is signed with the first Apple Development certificate in your keychain, or ad hoc when there is none. With a stable signing identity, folder permission grants are still valid after a rebuild
- The app is registered with Launch Services after each build, for Show in Finder and the Open in OpenFiles service
- `scripts/release.sh` makes the notarized `OpenFiles.app.zip` for a GitHub release. It needs a Developer ID Application certificate and a notarytool keychain profile named `OpenFiles-notary`

## Contributing

Pull requests are welcome. See [CONTRIBUTING.md](.github/CONTRIBUTING.md).

1. Fork the repository
2. Create a branch (`git checkout -b fix/your-change`)
3. Make and test your changes
4. Commit and push the branch
5. Open a pull request and sign the statement in the form

## Author

PlexPixel ([plexpixel.com](https://plexpixel.com))

## License

Copyright (C) 2026 PlexPixel. All rights reserved. See [LICENSE](LICENSE).

---

**⭐ If OpenFiles is on your Mac every day, please star the repository!**

## ☕ Buy me a coffee

OpenFiles is free. If it is part of your day, consider supporting its development.

[![Buy me a coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black)](https://plexpixel.com/donate)

**Donations are used for:**

- ☕ Continued development
- 🚀 New features
- 🐛 Faster fixes and updates
- 📚 Better documentation

---

*Made with ❤️ for people who miss Windows 10 File Explorer on macOS.*
