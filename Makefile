.PHONY: deps test mac ios package repo

deps:
	./scripts/fetch-deps.sh

mac: deps
	cmake -S vendor/airplay2-sender-cpp -B build/mac -DCMAKE_BUILD_TYPE=Release
	cmake --build build/mac --parallel

test: mac
	ctest --test-dir build/mac --output-on-failure

ios: deps
	./scripts/build-ios.sh

package: ios
	./scripts/build-package.sh

repo: package
	./scripts/generate-repo.sh

.PHONY: spotify6
spotify6:
	./scripts/build-spotify6.sh
