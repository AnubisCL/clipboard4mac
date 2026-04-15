# Clipboard4Mac - Clipboard History Manager

## Overview

A lightweight macOS menu bar application that automatically records clipboard history and allows users to quickly search and re-paste previously copied text content. Supports macOS Ventura 13.0+.

## Requirements

- macOS Ventura 13.0+ minimum
- Swift + SwiftUI
- Menu bar only (no Dock icon, no main window) — requires `LSUIElement = true` in Info.plist
- Minimal system resource usage

## Architecture

```
clipboard4mac/
├── Clipboard4MacApp.swift        # App entry, MenuBarExtra registration
├── Models/
│   └── ClipboardItem.swift       # Clipboard item data model
├── Services/
│   ├── ClipboardMonitor.swift    # System clipboard change detection
│   └── HistoryStore.swift        # JSON file persistence, organized by date
├── Views/
│   ├── MenuBarView.swift         # Main popover UI (list + search)
│   ├── ClipboardItemRow.swift    # Single history row view
│   └── SettingsView.swift        # Settings: custom shortcut, login item
├── Resources/
│   └── zh-Hans.lproj/
│       └── Localizable.strings   # Simplified Chinese strings
└── Assets.xcassets/              # App icon
```

## Data Model

### ClipboardItem

| Field | Type | Description |
|-------|------|-------------|
| id | UUID | Unique identifier |
| content | String | Text content (max 5000 chars, truncated at capture with `[truncated]` suffix) |
| timestamp | Date | Copy timestamp |

### Content Truncation

- Content exceeding 5000 characters is truncated at the time of capture
- A `[truncated]` suffix is appended to indicate data loss
- Only the truncated version is stored — original full content is discarded

### Duplicate Handling

- If the new clipboard content matches the most recent existing item, update its timestamp instead of creating a duplicate
- Only consecutive duplicates are collapsed (copy same text twice in a row = dedupe; copy A, copy B, copy A = both A entries kept)

## Core Components

### ClipboardMonitor

- Uses `NSPasteboard.changeCount` to detect clipboard changes (near-zero overhead)
- Polls every 0.5 seconds, only compares integer changeCount, never reads content unless changed
- Only monitors text type (`NSPasteboard.TypeName.string`), ignores images and files
- Timer runs on a background `DispatchQueue` to avoid main thread blocking
- App lifecycle handling:
  - Observes `NSWorkspace.didWakeNotification` to resume monitoring after system wake
  - Observes `NSWorkspace.willSleepNotification` to pause monitoring before sleep
  - On wake: resumes polling normally (clipboard resets on sleep, so stale data is not an issue)
  - On relaunch: resumes from persisted state, no special state restoration needed

### HistoryStore

- Storage path: `~/Library/Application Support/Clipboard4Mac/history/`
- File naming: `YYYY-MM-DD.json`, one file per day
- Each file is a JSON array of `ClipboardItem`
- Marked `@MainActor @Observable` for SwiftUI reactivity
- File I/O performed in `nonisolated` methods on a serial `DispatchQueue` to avoid blocking main thread
- Loads on demand (when popover opens), not on app launch
- Initial load: last 50 items, lazy-load more on scroll to bottom
- **Search behavior:** When the user types in the search bar, loads all history files from the last 7 days and filters across all of them (not just the initially loaded 50 items)

### Retention Policy

- History older than 30 days is automatically deleted on app launch
- No per-day file size limit (individual clipboard items are already capped at 5000 chars)
- "Clear today's history" button clears only today's file
- "Clear all history" button in settings removes all history files

### MenuBarView

- Uses `MenuBarExtra` with `.menuBarExtraStyle(.window)` for a true popover with search support
- Top: search bar (auto-focus when popover opens, Escape closes popover)
- Middle: scrollable history list (content preview truncated + timestamp)
- Bottom: "Clear today's history" button
- Click an item -> copy to clipboard -> popover auto-closes
- Tab cycles between search bar and list
- All interactive elements have VoiceOver labels

### Global Shortcut

- Default shortcut: `Cmd+Option+V` to toggle popover (avoids conflict with system `Cmd+Shift+V` "Paste and Match Style")
- Users can customize the shortcut in Settings
- Shortcut stored in `UserDefaults`, applied via `NSEvent.addGlobalMonitorForEvents`
- **Note:** Global hotkey monitoring requires Accessibility permission (System Preferences > Privacy > Accessibility)
- On first launch, app prompts user to grant Accessibility permission if not already granted
- If permission is denied: shortcut is disabled, popover still accessible by clicking menu bar icon
- SettingsView provides a shortcut recorder field (press keys to bind)

### SettingsView

- Shortcut recorder: click to record, press key combination to set
- Login item toggle: enable/disable auto-start on boot
- "Clear all history" button

## Performance

- `changeCount` polling: minimal CPU (integer comparison only, background thread)
- Content read only on actual clipboard change
- Lazy loading: initial load capped at 50 items
- Single item content limit: 5000 characters
- No in-memory cache of all history
- Expected memory footprint: < 10MB
- No Dock icon, menu bar only (`LSUIElement = true`)

## Error Handling

- File read/write failures: silently ignore, monitoring continues
- Empty or non-text clipboard content: skip without logging
- Accessibility permission denied: graceful degradation, menu bar click still works

## Permissions

- **Accessibility:** Required for global shortcut. App prompts on first launch. Graceful degradation if denied.
- **Clipboard reading:** No special permission required.

## Startup

- Optional login item via `SMAppService.mainApp.register()` / `.unregister()` (macOS 13+ API)
- Toggle available in SettingsView

## Localization

- UI displays in Simplified Chinese (`zh-Hans`)
- All user-facing strings use `NSLocalizedString` / SwiftUI `LocalizedStringKey`
- Strings catalog: `Resources/zh-Hans.lproj/Localizable.strings`
- Key UI strings include:

| Key | Simplified Chinese |
|-----|-------------------|
| Search placeholder | 搜索剪贴板历史 |
| Clear today | 清除今天的历史 |
| Clear all | 清除所有历史 |
| Settings | 设置 |
| Shortcut | 快捷键 |
| Click to record | 点击此处录制快捷键 |
| Login at startup | 开机自动启动 |
| Grant accessibility | 需要辅助功能权限来使用全局快捷键 |
| No history | 暂无记录 |
| Item copied | 已复制 |

## Out of Scope (YAGNI)

- Image/file clipboard history
- Cross-device sync
- Tags/groups/folders
- Cloud backup
