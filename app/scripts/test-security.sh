#!/usr/bin/env bash
# The app's logic, compiled without the app. Any arguments are published score
# files to read as well.
set -euo pipefail
cd "$(dirname "$0")/.."
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
swiftc -parse-as-library Sources/Services/RemoteData.swift Sources/Models/Catalog.swift \
  Tests/RemoteDataTests.swift -o "$test_dir/remote-data-tests"
"$test_dir/remote-data-tests"
swiftc -parse-as-library Sources/Models/{Catalog,Match,Pages,Cricket,MomentTracker,AppPrefs}.swift \
  Sources/Dev/{DemoScript,DemoCricket}.swift Tests/MatchTests.swift -o "$test_dir/match-tests"
"$test_dir/match-tests" Resources/SeedCatalog.json "$@"
swiftc -parse-as-library Sources/Models/{Catalog,Match,Cricket,Pages,Upcoming}.swift Tests/PageTests.swift -o "$test_dir/page-tests"
"$test_dir/page-tests"
swiftc -parse-as-library Sources/Models/DataStatus.swift Tests/DataStatusTests.swift \
  -o "$test_dir/data-status-tests"
"$test_dir/data-status-tests"
swiftc -parse-as-library Sources/Models/ScorePass.swift Tests/ScorePassTests.swift -o "$test_dir/score-pass-tests"
"$test_dir/score-pass-tests"
swiftc -parse-as-library Sources/Services/BadgeTint.swift Sources/Models/{Catalog,AppPrefs}.swift \
  Tests/LookTests.swift -o "$test_dir/look-tests"
"$test_dir/look-tests"
