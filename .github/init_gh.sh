#!/usr/bin/env bash
# init_gh.sh — Create and populate Orthodox Tradition's GitHub Actions environments
# ("windows-store", "play-store", "app-store").
# Usage: gh auth login  (then run this script)
#        REPO=vandengrid/orthodox-tradition bash .github/init_gh.sh
#
# Fill in the real values below FIRST (Partner Center / Microsoft Entra for
# windows-store, Play Console / Google Cloud for play-store, App Store Connect
# for app-store) before running this. Re-run any time a value rotates (e.g. a
# client secret expires). Never commit real secret values.

set -euo pipefail

REPO="${REPO:-vandengrid/orthodox-tradition}"

set_var() {
  local env=$1 name=$2 value=$3
  gh api --method POST "repos/$REPO/environments/$env/variables" \
    --input - <<< "{\"name\":\"$name\",\"value\":\"$value\"}" > /dev/null
  echo "  var    $name"
}

set_secret() {
  local env=$1 name=$2 value=$3
  gh secret set "$name" --body "$value" --env "$env" --repo "$REPO"
  echo "  secret $name"
}

# ─────────────────────────────────────────────
# windows-store environment
# ─────────────────────────────────────────────
echo "Creating environment: windows-store"
gh api --method PUT "repos/$REPO/environments/windows-store" > /dev/null

echo "Setting windows-store variables..."
# Product ID of Orthodox Tradition's listing, from Partner Center > Apps and games >
# Orthodox Tradition > App identity (NOT the Package/Identity Name used in pubspec.yaml).
set_var windows-store STORE_PRODUCT_ID    "9PXXXXXXXXXX"
# Keep this "false" until the very first submission is live in the Store --
# see the note in .github/workflows/windows-store-release.yml.
set_var windows-store WINDOWS_STORE_LIVE  "false"

echo "Setting windows-store secrets..."
# From Microsoft Entra admin center (entra.microsoft.com) > Identity > Overview.
set_secret windows-store AZURE_AD_TENANT_ID             "your-entra-tenant-id"
# Entra admin center > App registrations > (the app registered for Partner
# Center API access) > Application (client) ID.
set_secret windows-store AZURE_AD_APPLICATION_CLIENT_ID "your-entra-app-client-id"
# Same app registration > Certificates & secrets > client secret VALUE.
set_secret windows-store AZURE_AD_APPLICATION_SECRET    "your-entra-app-client-secret"
# Partner Center > Account settings > Organization profile (Seller ID).
set_secret windows-store SELLER_ID                      "your-partner-center-seller-id"

echo "windows-store environment ready."
echo

# ─────────────────────────────────────────────
# play-store environment
# ─────────────────────────────────────────────
echo "Creating environment: play-store"
gh api --method PUT "repos/$REPO/environments/play-store" > /dev/null

echo "Setting play-store variables..."
# The applicationId in android/app/build.gradle.kts.
set_var play-store PLAY_PACKAGE_NAME "com.vandengrid.orthodox_way"
# Track to release to on every tag once live.
set_var play-store PLAY_TRACK        "production"
# Keep "false" until the first release (uploaded by hand in Play Console) is
# live -- see the note in .github/workflows/android-play-release.yml.
set_var play-store PLAY_STORE_LIVE   "false"

echo "Setting play-store secrets..."
# Base64 of the Vandengrid upload keystore (GitHub secrets are text):
#   base64 -w0 vandengrid-upload.keystore
# The keystore itself is never committed.
set_secret play-store ANDROID_KEYSTORE_BASE64   "base64-of-the-upload-keystore"
# The password used for both storePassword and keyPassword (PKCS12 requires
# they match).
set_secret play-store ANDROID_KEYSTORE_PASSWORD "your-keystore-password"
set_secret play-store ANDROID_KEY_ALIAS         "vandengrid-upload"

echo "Setting play-store keyless Google auth variables..."
# Workload Identity Federation (no JSON key). Resource names, not secrets.
# Google Cloud > IAM & Admin > Workload Identity Federation > pool "github" >
# provider "github" > full resource name.
set_var play-store GCP_WIF_PROVIDER    "projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/github/providers/github"
# The service account invited in Play Console > Users and permissions with
# release permissions.
set_var play-store GCP_SERVICE_ACCOUNT "play-release@PROJECT_ID.iam.gserviceaccount.com"

echo "play-store environment ready."
echo

# ─────────────────────────────────────────────
# app-store environment (iOS and macOS)
# ─────────────────────────────────────────────
echo "Creating environment: app-store"
gh api --method PUT "repos/$REPO/environments/app-store" > /dev/null

echo "Setting app-store variables..."
# developer.apple.com > Account > Membership details > Team ID (10 characters).
set_var app-store APPLE_TEAM_ID          "ABCDE12345"
# Must match PRODUCT_BUNDLE_IDENTIFIER in ios/ and macos/ and the app record in
# App Store Connect. Permanent once registered with Apple.
set_var app-store IOS_BUNDLE_ID          "com.vandengrid.orthodoxWay"
# "true" once the app record exists in App Store Connect and the API key below
# is set -- CI then signs and uploads every tag to TestFlight.
set_var app-store APP_STORE_CONNECT_READY "false"
# "true" only after the first App Store submission (made by hand) is approved --
# CI then also submits each tag for review with its release notes.
set_var app-store APP_STORE_LIVE         "false"

echo "Setting app-store secrets..."
# App Store Connect > Users and Access > Integrations > App Store Connect API >
# Team Keys > "+" with the Admin role (cloud-managed signing needs it).
set_secret app-store ASC_KEY_ID          "your-key-id"
set_secret app-store ASC_ISSUER_ID       "your-issuer-id"
# The AuthKey_<id>.p8 file downloads ONCE -- base64 it (base64 -w0 AuthKey_<id>.p8).
set_secret app-store ASC_KEY_P8_BASE64   "base64-of-the-p8-key"

echo "app-store environment ready."
echo

# ---------------------------------------------------------------------------
# web environment (Cloudflare Pages, tradition.vandengrid.com)
# ---------------------------------------------------------------------------
echo "Creating environment: web"
gh api --method PUT "repos/$REPO/environments/web" > /dev/null

# Cloudflare dashboard > the account's home page (the id in the URL).
set_var web CLOUDFLARE_ACCOUNT_ID "your-cloudflare-account-id"
# Workers & Pages > the Pages project (created once by hand, no Git connection;
# custom domain tradition.vandengrid.com).
set_var web CF_PAGES_PROJECT      "orthodox-tradition"
# Manage account > Account API tokens > a token with Pages: Edit only.
set_secret web CLOUDFLARE_API_TOKEN "your-cloudflare-api-token"

echo "web environment ready."
echo
echo "Replace the dummy values above with real ones before running, or edit"
echo "them afterward from Settings > Environments > <env> in GitHub."
