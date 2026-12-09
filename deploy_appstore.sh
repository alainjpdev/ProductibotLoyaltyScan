#!/bin/bash
set -e

KEY_ID="Z55J4H4D8L"
ISSUER_ID="951b5e99-0f40-4040-800d-9f710e985c97"
KEY_PATH="$HOME/.appstoreconnect/private_keys/AuthKey_${KEY_ID}.p8"
TEAM_ID="DSVRALKN65"

if [ ! -f "$KEY_PATH" ]; then
  echo "❌ No se encontró la llave API en: $KEY_PATH"
  exit 1
fi

echo "🚀 Desplegando Top Scan (iOS) a App Store Connect..."

echo "⚙️  1/3 Regenerando proyecto con XcodeGen..."
xcodegen generate

rm -rf build/ProductibotLoyaltyScan.xcarchive build/AppStoreExport

echo "📦 2/3 Creando Archive de Release..."
xcodebuild clean archive \
  -project ProductibotLoyaltyScan.xcodeproj \
  -scheme ProductibotLoyaltyScan \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/ProductibotLoyaltyScan.xcarchive \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID" \
  CODE_SIGN_STYLE="Automatic" \
  DEVELOPMENT_TEAM="$TEAM_ID"

echo "☁️  3/3 Exportando y subiendo a App Store Connect..."
xcodebuild -exportArchive \
  -archivePath build/ProductibotLoyaltyScan.xcarchive \
  -exportOptionsPlist ExportOptions.plist \
  -exportPath build/AppStoreExport \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID"

echo "✅ Top Scan (iOS) subido exitosamente a App Store Connect!"
