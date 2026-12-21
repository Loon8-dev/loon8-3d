# SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
# SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
# SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
# SPDX-License-Identifier: Apache-2.0

# Makefile - loon8-3d
#
# The walkable Loon8 bank as a native Flutter app on flutter_scene: the hall,
# the two desks and their product cards, the menu tree and the concierge, on
# Android, iOS, web, macOS, Windows and Linux. Native rendering needs Flutter
# GPU, which is enabled on the platform by the shipped config; web needs
# nothing.

SHELL := /bin/bash
VERSION ?= $(shell cat VERSION 2>/dev/null | tr -d '[:space:]')
WEB_PORT ?= 4300
BLENDER ?= blender
APP_URL ?=
APP_STORE_URL ?=

# Market data is deployment data: pass the records in LOON8_MARKETS, or set
# them once in the environment of the shell that runs make. The records are a
# JSON list, so the value is shell-quoted and never word-split by the recipe.
squote = $(subst ','\'',$(1))
DEFINES = \
        --dart-define=LOON8_MARKETS='$(call squote,$(LOON8_MARKETS))' \
        --dart-define=LOON8_MARKET=$(or $(LOON8_MARKET),ca) \
        --dart-define=LOON8_APP_URL='$(call squote,$(APP_URL))' \
        --dart-define=LOON8_APP_STORE_URL='$(call squote,$(APP_STORE_URL))'

.PHONY: help pub-get analyze test format format-check brand grid web build-web \
        run-web android apk run-android install-android clean

help: ## This help
	@grep -hE '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  %-12s %s\n", $$1, $$2}'

pub-get: ## Resolve dependencies
	flutter pub get

analyze: ## flutter analyze
	flutter analyze

test: ## Unit and widget tests
	flutter test

format: ## dart format
	dart format lib test

format-check: ## Fail when formatting drifts
	dart format --set-exit-if-changed lib test

check: analyze test ## Analyze, then test

brand: ## Re-render the Loon8 launcher and app icons from the bundled mark
	python3 tool/brand_icons.py

grid: ## Measure the walk collision grid from the model (prints rows for lib/stations.dart)
	$(BLENDER) -b --factory-startup -P tool/walk_grid.py -- assets/models/bank.glb

web: ## Build the web bundle into build/web
	flutter build web --release $(DEFINES) --build-name=$(VERSION)

build-web: web ## Alias for web

run-web: ## Serve build/web locally on http://localhost:$(WEB_PORT)
	@cd build/web && python3 -m http.server $(WEB_PORT)

android: ## Build the debug APK
	flutter build apk --debug $(DEFINES) --build-name=$(VERSION)

apk: android ## Alias for android

run-android: ## Run the app on the connected Android device or emulator
	@serial=$$(python3 tool/android.py device) || exit 1; \
		echo "android: running on $$serial"; \
		flutter run -d "$$serial" $(DEFINES)

install-android: android ## Install the debug APK on the device and open it
	@python3 tool/android.py install build/app/outputs/flutter-apk/app-debug.apk

clean: ## Flutter clean
	flutter clean
