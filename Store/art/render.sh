#!/bin/sh
# Draws the App Store images into .build/store from the real screens in Store/art/screens.
set -eu
cd "$(dirname "$0")/../.."
mkdir -p .build/store
swiftc -swift-version 6 -target arm64-apple-macos26.0 Shared/Hand/PalmShape.swift Shared/Hand/Paint.swift Shared/Hand/PalmPose.swift Shared/Hand/PalmEye.swift \
  Shared/Hand/PalmPortrait.swift App/Check/MoodView.swift App/Settings/AppIcon.swift App/Settings/IconArt.swift Store/art/*.swift -o .build/store/render
.build/store/render Store/art/screens .build/store
