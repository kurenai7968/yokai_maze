# 《百鬼結界 TD》原生行動端打包指南（Android / iOS）

專案已完成 Mobile 原生發佈前置設定：
- **橫向雙面自動旋轉**（`sensor_landscape`）＋ **Safe Area 劉海／動態島／底部手勢條避讓**（`SafeAreaHelper`）。
- **App 生命週期保護**：切換背景自動暫停戰鬥、暫停 BGM 並即時保存 `save_profile.json` 與 `run_snapshot.json`；Android 返回鍵優先關閉彈窗或安全回主選單（`quit_on_go_back=false`）。
- **專屬水墨圖示與啟動頁**：
  - `res://assets/icons/app_icon.png`（`1024×1024`，App Store / 通用圖示）
  - `res://assets/icons/android_adaptive_fg.png` & `android_adaptive_bg.png`（`432×432`，Android 自適應安全區圖示）
  - `res://assets/icons/boot_splash.png`（`1280×720`，和紙鳥居啟動畫面）

---

## 1. 事前準備（僅需設定一次）
1. 在 Godot 4.8 編輯器點擊 **Editor → Manage Export Templates**，安裝對應 `4.8.stable` 的匯出樣板。
2. 專案根目錄的 `export_presets.cfg` 已內建三個預設：
   - `Web`（Vercel HTML5 預覽）
   - `Android`（`com.kurenai.yokaimaze`，minSdk 24 / targetSdk 36，支援 `arm64-v8a` + `armeabi-v7a`）
   - `iOS`（`com.kurenai.yokaimaze`，Universal iPhone & iPad）

---

## 2. 打包 Android（`.apk` 測試版 / `.aab` 上架版）

### 安裝工具
- 安裝 JDK 17+（本機已驗證 Temurin JDK）與 Android SDK（需含 `build-tools;36.1.0` 與 `platform-tools`）。
- 方式 A（GUI）：於 Godot **Editor → Editor Settings → Export → Android** 填入 `Java SDK Path`、`Android SDK Path` 與 `Debug Keystore`。
- 方式 B（CLI 環境變數，免修改全域編輯器設定）：直接帶入 `ANDROID_HOME`、`JAVA_HOME` 與 `GODOT_ANDROID_KEYSTORE_DEBUG_*`。

> 註：`export_presets.cfg` 預設採非 Gradle 快速打包（`gradle_build/use_gradle_build=false`），因此 `min_sdk`/`target_sdk` 保持空字串以使用 Godot 4.8 樣板預設值（24 / 36）；若需自訂 SDK 版本或匯出 `.aab`，請改啟用 `Use Gradle Build`。

### 匯出與實機安裝指令（macOS 已實測通過）
```bash
# 1. 先確認全部單元測試通過
godot --headless --path . res://tests/test_scene.tscn

# 2. 匯出實機試玩 Debug APK（CLI 環境變數版）
mkdir -p build/android
ANDROID_HOME="$HOME/Library/Android/sdk" \
JAVA_HOME="/Library/Java/JavaVirtualMachines/temurin-27.jdk/Contents/Home" \
GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$HOME/.android/debug.keystore" \
GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey" \
GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android" \
godot --headless --path . --export-debug "Android" build/android/yokai_maze_debug.apk

# 3. 接上 Android 手機（開啟 USB 偵錯）並安裝測試
"$HOME/Library/Android/sdk/platform-tools/adb" install -r build/android/yokai_maze_debug.apk

# 4. 上架 Google Play 時於 Export 面板改用 Gradle Build + Export Format=AAB 並填入 Release Keystore，再執行：
godot --headless --path . --export-release "Android" build/android/yokai_maze.aab
```

---

## 3. 打包 iOS（Xcode / TestFlight）

### 事前設定
1. 在 macOS 安裝最新版 **Xcode** 並登入 Apple Developer 帳號。
2. 於 Godot **Project → Export → iOS** 填入你的 `App Store Team ID`（10 碼英數）並確認 `Bundle Identifier`（預設 `com.kurenai.yokaimaze`）。

### 匯出與實機安裝
```bash
mkdir -p build/ios
godot --headless --path . --export-release "iOS" build/ios/yokai_maze.ipa
```
Godot 會在 `build/ios/` 產出完整的 `.xcodeproj`：
1. 用 Xcode 開啟 `build/ios/yokai_maze.xcodeproj`。
2. 在 **Signing & Capabilities** 勾選 *Automatically manage signing* 並選擇 Team。
3. 接上 iPhone 按 **Run (`⌘R`)** 即可實機測試，或點 **Product → Archive** 上傳 TestFlight / App Store Connect。
