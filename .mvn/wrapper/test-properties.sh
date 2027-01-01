#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Exercise the project's Unix wrapper using only an isolated local tool directory.
set -eu
shell=$(command -v "${1:-sh}")
dir=$(mktemp -d "${TMPDIR:-/tmp}/wrapper.XXXXXXXX")
dir=$(cd "$dir" && pwd -P)
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/.mvn/wrapper" "$dir/tools"
cp "$(dirname "$0")/../../mvnw" "$dir/mvnw"
for tool in uname dirname basename tr sed mkdir cat chmod; do
  ln -s "$(command -v "$tool")" "$dir/tools/$tool"
done
cat > "$dir/tools/java" <<'STUB'
#!/bin/sh
set -eu
[ "$#" = 9 ] && [ "$1" = "-cp" ] && [ "$3" = org.apache.maven.wrapper.DistributionInstaller ] || exit 2
[ "$6" = mvn ] && [ "$7" = 3.4.0 ] || exit 3
case "$5" in
  "$HOME/cache/wrapper/dists/"*) ;;
  *) exit 4 ;;
esac
printf '%s\n' "$4" "$8" "$9" > "$HOME/seen"
mkdir -p "$5/bin"
cat > "$5/bin/mvn" <<'LAUNCH'
#!/bin/sh
[ "$#" = 2 ] && [ "$1" = "-o" ] && [ "$2" = "two words" ] || exit 5
: > "$HOME/launched"
LAUNCH
chmod +x "$5/bin/mvn"
STUB
chmod +x "$dir/tools/java"
cd "$dir"
props=.mvn/wrapper/maven-wrapper.properties
jar=.mvn/wrapper/maven-wrapper.jar
url='file:///offline/apache-maven-3.10.3-bin.zip'
printf 'fixture\n' > "$jar"
total=0
errors=0

wrapper() {
  rm -rf cache
  rm -f seen launched
  env -i HOME="$dir" PATH="$dir/tools" MAVEN_USER_HOME="$dir/cache" \
    "$shell" "$dir/mvnw" -o "two words" >out 2>&1
}

check() {
  total=$((total + 1))
  if ! "$@"; then
    printf 'FAIL %s %s\n' "$1" "${2:-EOF}" >&2
    errors=$((errors + 1))
  fi
}

configured() {
  wrapper && [ -f launched ] && [ "$(sed -n '1p' seen)" = "$url" ]
}

missing() {
  ! wrapper && [ ! -f launched ] && [ ! -f seen ] && grep -q 'cannot read distributionUrl' out
}

for ending in '\n' '\r\n' ''; do
  printf 'ignored=true\ndistributionUrl=%s%b' "$url" "$ending" > "$props"
  check configured "$ending"
done
printf 'distributionUrl=file:///first.zip\ndistributionUrl=%s' "$url" > "$props"
check configured last-key
printf 'ignored=true' > "$props"
check missing absent
: > "$props"
check missing empty
printf 'distributionUrl=file\\:///offline/apache-maven-3.10.3-bin.zip\r\n' > "$props"
check configured escaped

forwarded() {
  configured && grep -qx "distributionSha${bits}Sum=$checksum" seen
}

invalid() {
  ! wrapper && [ ! -f launched ] && [ ! -f seen ] && grep -q "Failed to validate Maven wrapper SHA-$bits" out
}

for bits in 256 512; do
  if command -v "sha${bits}sum" >/dev/null; then
    ln -s "$(command -v "sha${bits}sum")" "$dir/tools/sha${bits}sum"
    checksum=$("sha${bits}sum" "$jar")
  else
    [ -x "$dir/tools/shasum" ] || ln -s "$(command -v shasum)" "$dir/tools/shasum"
    checksum=$(shasum -a "$bits" "$jar")
  fi
  checksum=${checksum%% *}
  for ending in '\n' '\r\n' ''; do
    printf 'distributionUrl=%s\nwrapperSha%sSum=%s%b' "$url" "$bits" "$checksum" "$ending" > "$props"
    check configured "valid-$bits-${ending:-EOF}"
    printf 'distributionUrl=%s\nwrapperSha%sSum=%0*d%b' "$url" "$bits" "$((bits / 4))" 0 "$ending" > "$props"
    check invalid "$bits-${ending:-EOF}"
    printf 'distributionUrl=%s\ndistributionSha%sSum=%s%b' "$url" "$bits" "$checksum" "$ending" > "$props"
    check forwarded "$bits-${ending:-EOF}"
  done
done
[ "$errors" = 0 ] || exit 1
echo "PASS $total wrapper property cases"
