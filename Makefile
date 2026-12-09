define rsync_filtered
	rsync -a --include='*.png' --include='*.dds' --include='*.xml' --include='*/' --exclude='*' $(1) $(2)
endef

.PHONY: build
build: ./out/color-DMG-RLD-FSR-VR

./out/color-DMG-RLD-FSR-VR:
# `/mnt/hgfs/wot` is how my windows installation of WoT is mounted inside Linux VM i use to build icons.
# adjust path according to your setup (whatever you have, WSL2 or a `make` installed into native windows git-bash)
	@npm run build -- --fresh --game-dir /mnt/hgfs/wot/res

.PHONY: clean
clean:
	@rm -rf ./out/.atlases
	@rm -rf ./out/.release
	@rm -rf ./out/clear-DMG-RLD-FSR-VR
	@rm -rf ./out/clear-simple
	@rm -rf ./out/color-DMG-RLD-FSR-VR
	@rm -rf ./out/color-simple

.PHONY: dist
dist: build dist-copy

# copy already built icons from ./out into the committed PogS-* dirs (no building)
.PHONY: dist-copy
dist-copy:
	@mkdir -p ./PogS-clear-simple/res_mods
	@mkdir -p ./PogS-clear-DMG-RLD-FSR-VR/res_mods
	@mkdir -p ./PogS-color-simple/res_mods
	@mkdir -p ./PogS-color-DMG-RLD-FSR-VR/res_mods
	@$(call rsync_filtered,./out/clear-simple/res_mods/,./PogS-clear-simple/res_mods/)
	@$(call rsync_filtered,./out/color-simple/res_mods/,./PogS-color-simple/res_mods/)
	@$(call rsync_filtered,./out/clear-DMG-RLD-FSR-VR/res_mods/,./PogS-clear-DMG-RLD-FSR-VR/res_mods/)
	@$(call rsync_filtered,./out/color-DMG-RLD-FSR-VR/res_mods/,./PogS-color-DMG-RLD-FSR-VR/res_mods/)
	echo "Icons were built and distributed into corresponding directories"

# --- release flow ---------------------------------------------------------------------------------------------
# `make release` does all the mechanical work for the WoT version installed in $(GAME_DIR):
#   1. picks the version from $(GAME_DIR)/version.xml (scripts/wot-version.sh)
#   2. creates/switches to branch `wot.<version>` (from master; refuses to start from any other branch)
#   3. fresh build + copy into PogS-* dirs + zip archives into ./release
#   4. drops a marker in $(STAMP_DIR), so the next `make release` for the same version is a no-op
# Committing (see CLAUDE.md for the commit split), push and PR are done afterwards, by hand or by Claude.
# Redo the same version: `make release-reset release`.
GAME_DIR ?= /mnt/hgfs/wot
STAMP_DIR ?= .data/stamps
VERSION := $(shell WOT_GAME_DIR=$(GAME_DIR) scripts/wot-version.sh full 2>/dev/null)
BRANCH := wot.$(VERSION)
STAMP := $(STAMP_DIR)/release-$(VERSION)

.PHONY: release
release: $(STAMP)
	@echo "release $(VERSION) is ready on branch $(BRANCH): archives in ./release, stamp $(STAMP)"

$(STAMP): | check-version release-branch
	@npm run build -- --fresh --game-dir $(GAME_DIR)/res
	@$(MAKE) --no-print-directory dist-copy zips
	@mkdir -p $(STAMP_DIR) && touch $@

.PHONY: check-version
check-version:
	@test -n "$(VERSION)" || { echo "cannot read WoT version from $(GAME_DIR)/version.xml (set GAME_DIR=...)" >&2; exit 1; }

.PHONY: release-branch
release-branch:
	@cur=$$(git branch --show-current); \
	if [ "$$cur" = "$(BRANCH)" ]; then :; \
	elif git show-ref --verify --quiet refs/heads/$(BRANCH); then git checkout $(BRANCH); \
	elif [ "$$cur" = "master" ]; then git checkout -b $(BRANCH); \
	else echo "on branch '$$cur': switch to master (or $(BRANCH)) first" >&2; exit 1; fi

.PHONY: zips
zips:
	@mkdir -p ./release
	@for set in clear-simple color-simple clear-DMG-RLD-FSR-VR color-DMG-RLD-FSR-VR; do \
		rm -f ./release/PogS-$$set.zip; \
		(cd ./out/$$set && zip -q -r -X -0 ../../release/PogS-$$set.zip res_mods) || exit 1; \
	done
	@echo "Release archives were created in ./release"

.PHONY: release-reset
release-reset: check-version
	@rm -f $(STAMP) && echo "removed $(STAMP)"
