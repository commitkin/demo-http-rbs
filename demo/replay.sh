#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
image=ruby:3.4.8-bookworm@sha256:414d93f64867bcb587aefa61cb77141a2464f0bb9cff30a05044c6341c0a9450
name=http-rbs-replay-$$
cleanup() {
  docker rm -f "$name" >/dev/null 2>&1 || true
  docker image rm "$name" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
snapshot=214ce638f813820a3fe7e223fd7d4f4511713d08
check() {
  echo "$1  $2" | (cd "$work" && shasum -a 256 -c -)
}
curl -fsSL https://raw.githubusercontent.com/commitkin/commitkin/a162ce41b39c5d7da888b089bfd29dbddd685794/runner/assets/suite.rb -o "$work/suite.rb"
check b4712fba230fb5871d257662fa06ee4629056d5a59610cad393c26689899ff59 suite.rb
git clone -q https://github.com/commitkin/demo-rbs.git "$work/rbs"
for release in 4.0.3 4.1.3; do
  curl -fsSL "https://rubygems.org/gems/rbs-$release.gem" -o "$work/$release.gem"
done
check 5a7bf70e2628549d9a1f44eae447b2cfe55968a9c60cfff52693a4bdcc020e14 4.0.3.gem
check 0c4474a9751cdc14364bfad0b3e53678323bbdc2c31683b0445932867dbab8c4 4.1.3.gem
git archive --prefix=app/ "$snapshot" > "$work/source.tar"
run=(docker run --platform linux/amd64 -v "$work/suite.rb:/suite.rb:ro" -v "$work/source.tar:/inputs/source.tar:ro")
"${run[@]}" --name "$name" "$image" bash -ec 'ruby /suite.rb prepare Gemfile.lock && rm -rf /work'
docker commit "$name" "$name"
run+=(--rm --network none --cpus 2)
mkdir "$work/build"
build() {
  git -C "$work/rbs" archive --prefix=library/ "$2" > "$work/source.tar"
  "${run[@]}" -v "$work/build:/output" "$name" ruby /suite.rb build rbs.gemspec rbs
  mv "$work/build/change.gem" "$work/$1.gem"
}
build parent 007a3b3cca6d6c75d44f0334be1cb0fd1e1b9b3f
build candidate 88c726c58a80f188ffa1abf11df91660765df57b
attempt() {
  local gem=$1 variant=$2 expected=$3 result=0
  echo "=== RBS $gem / HTTP.rb $variant ==="
  git archive --prefix=app/ "$snapshot" > "$work/source.tar"
  if [[ "$variant" == fixed ]]; then
    tar xf "$work/source.tar" -C "$work"
    patch -d "$work/app" -p1 < demo/literal.patch
    check a1da67f5490795479e5a4b6e99eb2048ce9cec9c346f55ea65fbf0610dd9bcfb app/lib/http/timeout/per_operation.rb
    COPYFILE_DISABLE=1 tar cf "$work/source.tar" -C "$work" app
  fi
  "${run[@]}" -v "$work/$gem.gem:/inputs/change.gem:ro" \
    -e 'COMMITKIN_COMMAND=["bundle","exec","rake","test","-f","demo/Rakefile"]' \
    "$name" ruby /suite.rb test Gemfile.lock rbs 2>&1 | tee "$work/out" || result=$?
  echo "exit=$result"
  test "$result" = "$expected"
  grep -q 'Parsed .*core/array.rbs sha256=' "$work/out"
  if [[ "$expected" == 1 ]]; then
    grep -q 'per_operation.rb:12:41: .*Hash::_Pair' "$work/out"
    grep -q '1 assertions, 1 failures, 0 errors' "$work/out"
  else
    grep -q 'No type error detected' "$work/out"
  fi
}
attempt parent original 0
attempt candidate original 1
attempt candidate original 1
attempt candidate fixed 0
attempt 4.0.3 original 0
attempt 4.0.3 fixed 0
attempt 4.1.3 original 1
attempt 4.1.3 fixed 0
