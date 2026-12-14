#!/usr/bin/env bash
# From the evidence branch, run bash demo/replay.sh with Docker, git, curl and jq.
set -euo pipefail
app=bad7fcbb2a9f50148672b0ddfdecdf69713bdcab
parent=f38ca40c95f2d01302375b0f592a44bb09c07418
candidate=6471b328f8f932492020830e7344dc33dfc74656
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git archive --prefix=app/ "$app" > "$work/original.tar"
export GIT_INDEX_FILE="$work/index"
git read-tree "$app"
git apply --cached demo/trait.patch
git archive --prefix=app/ "$(git write-tree)" > "$work/fixed.tar"
unset GIT_INDEX_FILE
docker build --platform linux/amd64 --iidfile "$work/image" - < demo/Dockerfile
image=$(cat "$work/image")
cp demo/releases.sh "$work/"
cd "$work"
mkdir cache
curl -fsSL https://raw.githubusercontent.com/commitkin/commitkin/0812bd01e61bfc2cf3b44887fe02dc7710a08e66/runner/assets/composer_suite.php -o suite.php
echo "199d290721be606e32f9fd6467afecd6b98f6b37dd1bec6552d0ee5083a48a64  suite.php" | shasum -a 256 -c -
curl -fsSL https://codeload.github.com/commitkin/demo-monolog/tar.gz/$parent -o base.tar
curl -fsSL https://codeload.github.com/commitkin/demo-monolog/tar.gz/$candidate -o head.tar
common=(docker run --platform linux/amd64 --rm --cap-drop ALL --security-opt=no-new-privileges --pids-limit 512 --memory 4g -v "$PWD/suite.php:/composer_suite.php:ro" --entrypoint php)
"${common[@]}" -v "$PWD/cache:/opt/commitkin/composer-cache" -v "$PWD/original.tar:/inputs/source.tar:ro" "$image" /composer_suite.php prepare composer.lock
for rev in base head; do
  mkdir -p "dist-$rev"
  "${common[@]}" --network none -v "$PWD/$rev.tar:/inputs/source.tar:ro" -v "$PWD/dist-$rev:/output" \
    -e 'COMMITKIN_BUILD_SETUP=find . -exec touch -t 202611160000 {} +' "$image" /composer_suite.php build composer.json monolog/monolog
done
attempt() {
  echo "Monolog $1 / Import $2"
  status=0
  "${common[@]}" --network none -v "$PWD/cache:/opt/commitkin/composer-cache" -v "$PWD/dist-$1/change.zip:/inputs/change.zip:ro" \
    -v "$PWD/$2.tar:/inputs/source.tar:ro" -e CI=true -e 'COMMITKIN_SETUP=sh demo/setup.sh' \
    -e 'COMMITKIN_COMMAND=["vendor/bin/phpunit","--filter","testWritesToTheDatedFile$","Tests/Handler/RotatingFileHandlerTest.php"]' \
    "$image" /composer_suite.php test composer.lock monolog/monolog 2>&1 | tee "$4.log" || status=$?
  test "$status" = "$3"
  if [ "$status" = 1 ]; then
    grep -Fq 'Typed property Monolog\Handler\RotatingFileHandler::$nextRotation must not be accessed before initialization' "$4.log"
    grep -Fq 'RotatingFileHandlerTest::testWritesToTheDatedFile' "$4.log"
  else
    grep -Fq 'OK (1 test, 2 assertions)' "$4.log"
  fi
}
attempt base original 0 parent
attempt head original 1 candidate
attempt head original 1 retry
attempt head fixed 0 control
test "$(grep -h '^COMMITKIN_PACKAGE ' candidate.log retry.log control.log | sort -u | wc -l)" -eq 1
test "$(grep -h '^COMMITKIN_PACKAGE ' parent.log candidate.log | cut -d' ' -f2- | jq -r .dependencies | sort -u | wc -l)" -eq 1
image="$image" bash releases.sh
