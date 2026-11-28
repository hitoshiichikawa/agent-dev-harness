# The generated client is a separate Dart package with its own build_runner.
.PHONY: setup check format format-check analyze test golden gen gen-check run screenshot
FORMAT = find lib test integration_test -path lib/generated -prune -o -name '*.dart' ! -name '*.g.dart' ! -name '*.freezed.dart' -exec dart format

setup: gen

check: gen-check format-check analyze test
	@test ! -f .claude/hooks/common/check-gate.sh || bash .claude/hooks/common/check-gate.sh record

format:
	$(FORMAT) {} +

format-check:
	$(FORMAT) --output=none --set-exit-if-changed {} +

analyze:
	flutter analyze --no-pub --fatal-infos

test:
	flutter test --no-pub

golden:
	flutter test --no-pub --update-goldens test/

gen:
	sh tool/generate-client.sh
	flutter pub get
	dart run build_runner build

gen-check: gen
	git diff --exit-code -- lib/generated '*.g.dart' '*.freezed.dart'
	@test -z "$$(git ls-files --others --exclude-standard -- lib/generated '*.g.dart' '*.freezed.dart')" || (echo "Stage the generated files after 'make gen'"; exit 1)

run:
	flutter run

# 起動中の iOS シミュレータ / Android エミュレータの画面を取る
screenshot:
	mkdir -p screenshots
	@if xcrun simctl list devices booted 2>/dev/null | grep -q Booted; then \
	  xcrun simctl io booted screenshot screenshots/ios-$$(date +%s).png; \
	elif adb devices 2>/dev/null | grep -q device$$; then \
	  adb exec-out screencap -p > screenshots/android-$$(date +%s).png; \
	else echo "no booted simulator/emulator"; exit 1; fi
	@ls -t screenshots | head -1
