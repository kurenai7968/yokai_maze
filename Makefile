# 《百鬼結界 TD》常用開發、測試與多平台打包指令
# 使用 `make` 或 `make help` 查看所有可用指令；變數皆可於指令列覆寫，例如：
#   make deploy-ios IOS_DEVICE="Kurenai"
#   make android-emu AVD="Pixel_10_Pro_2"

.DEFAULT_GOAL := help

# --- 工具與路徑設定 (可用環境變數或 make VAR=... 覆寫) ---
GODOT ?= $(shell command -v godot 2>/dev/null || echo /opt/homebrew/bin/godot)
BUNDLE_ID ?= com.kurenai7968.yokaimaze
BUILD_DIR ?= build

# iOS
IOS_DEVICE ?= Kurenai
IOS_XCODEPROJ := $(BUILD_DIR)/ios/yokai_maze.xcodeproj
IOS_IPA := $(BUILD_DIR)/ios/yokai_maze.ipa

# Android
ANDROID_HOME ?= $(HOME)/Library/Android/sdk
JAVA_HOME ?= /Library/Java/JavaVirtualMachines/temurin-27.jdk/Contents/Home
ADB ?= $(ANDROID_HOME)/platform-tools/adb
EMULATOR ?= $(ANDROID_HOME)/emulator/emulator
AVD ?= Pixel_10_Pro
ANDROID_KEYSTORE ?= $(HOME)/.android/debug.keystore
ANDROID_KEYSTORE_USER ?= androiddebugkey
ANDROID_KEYSTORE_PASS ?= android
ANDROID_APK := $(BUILD_DIR)/android/yokai_maze_debug.apk
ANDROID_BUILD_TOOLS := $(shell ls -d $(ANDROID_HOME)/build-tools/* 2>/dev/null | sort -V | tail -n 1)

# Web
WEB_DIR := $(BUILD_DIR)/web
WEB_PORT ?= 8060

.PHONY: help test sim run editor subset-fonts \
	build-web serve-web \
	ios-devices build-ios install-ios launch-ios deploy-ios open-xcode \
	android-devices android-emu build-android install-android deploy-android verify-apk \
	clean

help: ## 顯示所有可用指令說明
	@echo "《百鬼結界 TD》Makefile 指令一覽："
	@echo ""
	@awk 'BEGIN {FS = ":.*## "} \
		/^# === / { gsub(/^# === | ===$$/, ""); printf "\n\033[1m%s\033[0m\n", $$0 } \
		/^[a-zA-Z0-9_-]+:.*## / { printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2 }' $(MAKEFILE_LIST)
	@echo ""
	@echo "常用覆寫範例：make deploy-ios IOS_DEVICE=\"Kurenai\" | make android-emu AVD=\"Pixel_10_Pro\""

# === 開發與測試 ===
test: ## 執行全部 headless 單元測試
	$(GODOT) --headless --path . res://tests/test_scene.tscn

sim: ## 執行平衡性模擬 (BalanceSimulator)
	$(GODOT) --headless --path . res://tests/balance_sim_scene.tscn

run: ## 於本機直接啟動遊戲預覽
	$(GODOT) --path .

editor: ## 以 Godot 編輯器開啟專案
	$(GODOT) -e --path .

subset-fonts: ## 依 5 語系 JSON 與腳本重新子集化日風雙字型 (Yuji Syuku + LXGW WenKai TC + Gowun Batang)
	@mkdir -p /tmp/yokai_raw_fonts
	@[ -f /tmp/yokai_raw_fonts/LXGWWenKaiTC-Regular.ttf ] || curl -fsSL -o /tmp/yokai_raw_fonts/LXGWWenKaiTC-Regular.ttf https://github.com/google/fonts/raw/main/ofl/lxgwwenkaitc/LXGWWenKaiTC-Regular.ttf
	@[ -f /tmp/yokai_raw_fonts/GowunBatang-Regular.ttf ] || curl -fsSL -o /tmp/yokai_raw_fonts/GowunBatang-Regular.ttf https://github.com/google/fonts/raw/main/ofl/gowunbatang/GowunBatang-Regular.ttf
	@[ -f /tmp/yokai_raw_fonts/YujiSyuku-Regular.ttf ] || curl -fsSL -o /tmp/yokai_raw_fonts/YujiSyuku-Regular.ttf https://github.com/google/fonts/raw/main/ofl/yujisyuku/YujiSyuku-Regular.ttf
	@[ -x /tmp/yokai_font_venv/bin/python ] || (python3 -m venv /tmp/yokai_font_venv && /tmp/yokai_font_venv/bin/pip install -q fonttools)
	/tmp/yokai_font_venv/bin/python tools/subset_fonts.py /tmp/yokai_raw_fonts
	$(GODOT) --headless --path . --import

# === Web 預覽 ===
build-web: ## 匯出 HTML5 Web 版至 build/web/
	mkdir -p $(WEB_DIR)
	$(GODOT) --headless --path . --export-release "Web" $(WEB_DIR)/index.html

serve-web: ## 啟動本機 HTTP 伺服器預覽 Web 版 (預設 port 8060)
	@echo "開啟 http://localhost:$(WEB_PORT) 試玩（Ctrl+C 停止）"
	python3 -m http.server $(WEB_PORT) --directory $(WEB_DIR)

# === iOS 打包與實機安裝 ===
ios-devices: ## 列出已連線／配對的 iOS 裝置
	xcrun devicectl list devices

build-ios: ## 匯出 iOS Debug .xcodeproj 與 .ipa
	mkdir -p $(BUILD_DIR)/ios
	$(GODOT) --headless --path . --export-debug "iOS" $(IOS_XCODEPROJ)

install-ios: ## 安裝 .ipa 至 iOS 實機 (預設 IOS_DEVICE=Kurenai)
	xcrun devicectl device install app --device "$(IOS_DEVICE)" $(IOS_IPA)

launch-ios: ## 於 iOS 實機啟動遊戲 (com.kurenai7968.yokaimaze)
	xcrun devicectl device process launch --device "$(IOS_DEVICE)" $(BUNDLE_ID)

deploy-ios: build-ios install-ios launch-ios ## 一鍵打包、安裝並啟動 iOS 實機

open-xcode: ## 以 Xcode 開啟匯出的 iOS 專案
	open $(IOS_XCODEPROJ)

# === Android 打包與實機／模擬器測試 ===
android-devices: ## 列出已連線的 Android 裝置與模擬器
	$(ADB) devices -l

android-emu: ## 啟動 Android 模擬器 (預設 AVD=Pixel_10_Pro)
	$(EMULATOR) -avd $(AVD) -netdelay none -netspeed full

build-android: ## 匯出已簽章的 Android Debug APK
	mkdir -p $(BUILD_DIR)/android
	ANDROID_HOME="$(ANDROID_HOME)" \
	JAVA_HOME="$(JAVA_HOME)" \
	GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$(ANDROID_KEYSTORE)" \
	GODOT_ANDROID_KEYSTORE_DEBUG_USER="$(ANDROID_KEYSTORE_USER)" \
	GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="$(ANDROID_KEYSTORE_PASS)" \
	$(GODOT) --headless --path . --export-debug "Android" $(ANDROID_APK)

install-android: ## 透過 adb 安裝 Debug APK 至裝置／模擬器
	$(ADB) install -r $(ANDROID_APK)

deploy-android: build-android install-android ## 一鍵打包並安裝 Android Debug APK

verify-apk: ## 驗證 APK 簽章與套件資訊
	"$(ANDROID_BUILD_TOOLS)/apksigner" verify --print-certs $(ANDROID_APK)
	"$(ANDROID_BUILD_TOOLS)/aapt2" dump badging $(ANDROID_APK) | head -n 15

# === 清理 ===
clean: ## 清除 build/ 打包產物
	rm -rf $(BUILD_DIR)
