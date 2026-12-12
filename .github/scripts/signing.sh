# Sourced by the TestFlight job on an ephemeral macOS runner.
: "${DISTRIBUTION_KEY_BASE64:?Missing distribution signing key}"
work=$(mktemp -d "$RUNNER_TEMP/signing.XXXXXXXX")
keychain="$work/signing.keychain-db"
cleanup_signing() {
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup_signing EXIT
key="$work/AuthKey_$KEY_ID.p8"
printf '%s\n' "$PRIVATE_KEY" > "$key"
printf '%s' "$DISTRIBUTION_KEY_BASE64" | base64 -D > "$work/signing.pem"
unset PRIVATE_KEY DISTRIBUTION_KEY_BASE64
node .github/scripts/distribution.mjs "$key" "$work/signing.pem" "$work"
openssl x509 -inform DER -in "$work/distribution.cer" -out "$work/distribution.pem"
fingerprint=$(openssl x509 -in "$work/distribution.pem" -noout -fingerprint -sha1 | cut -d= -f2 | tr -d :)
password=$(openssl rand -hex 24)
openssl pkcs12 -export -inkey "$work/signing.pem" -in "$work/distribution.pem" \
  -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 \
  -out "$work/signing.p12" -passout "pass:$password"
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 2400 "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$work/signing.p12" -k "$keychain" -P "$password" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" >/dev/null
security list-keychains -d user -s "$keychain" "$HOME/Library/Keychains/login.keychain-db"
unset password
security find-identity -v -p codesigning "$keychain" | grep -q "$fingerprint"
security cms -D -i "$work/app.mobileprovision" > "$work/profile.plist"
uuid=$(plutil -extract UUID raw "$work/profile.plist")
test "$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$work/profile.plist")" = "$TEAM.com.mylifer.homekitpass"
test "$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.developer.homekit' "$work/profile.plist")" = "true"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles"
cp "$work/app.mobileprovision" "$profiles/$uuid.mobileprovision"
