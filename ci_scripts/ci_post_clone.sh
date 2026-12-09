#!/bin/sh
set -e

echo "=========================================="
echo "🚀 Xcode Cloud: ci_post_clone hook"
echo "Target App: Top Scan"
echo "Team ID: DSVRALKN65"
echo "=========================================="

echo "Current directory: $(pwd)"
echo "CI Environment: ${CI:-false}"
echo "Build Number: ${CI_BUILD_NUMBER:-1}"

# Skip plugin/macro fingerprint validation in Xcode Cloud
defaults write com.apple.dt.Xcode IDESkipPackagePluginFingerprintValidatation -bool YES
defaults write com.apple.dt.Xcode IDESkipMacroFingerprintValidation -bool YES

echo "✅ Environment verified successfully for Top Scan."
