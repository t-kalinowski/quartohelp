# Refresh the Quarto documentation store

The `store-v2` release names each database `quarto.ragnar.store-<sha>`. `LATEST` contains the short commit ID of the `quarto-dev/quarto-web` checkout that supplied the pages. The builder leaves the database unindexed. `quartohelp::update_store()` builds the search indexes in the user's cache.

## Check for an existing build

Run from the quartohelp repository with the package installed.

```sh
gh release download store-v2 --pattern LATEST --output -
gh release view store-v2 --json assets \
  --jq '.assets | sort_by(.updatedAt)[] | [.updatedAt, .name, .size] | @tsv'
git ls-remote https://github.com/quarto-dev/quarto-web.git HEAD
```

If a newer database is already present, verify it below before paying for another build. [Test Store](../.github/workflows/test-store.yaml) checks each pull request with two HTML pages and deterministic embeddings. Run `Rscript scripts/test-store.R` for the same test locally.

## Build and publish

[Create Store](../.github/workflows/create-store.yaml) is a manual workflow. It runs one refresh at a time and stops before rendering or embedding if the versioned database already exists. For a new commit, it makes billable OpenAI `text-embedding-3-small` requests and publishes the result. It needs an `OPENAI_API_KEY` repository secret with billing enabled and a workflow token with `contents: write`.

After approval for both steps, dispatch the workflow on the remote branch containing the reviewed changes. A push to `main` also triggers the separate [Evaluate and Publish](../.github/workflows/eval-and-publish.yaml) workflow.

```sh
gh workflow run create-store.yaml --ref "$(git branch --show-current)"
```

The workflow tests retrieval, renders a fresh checkout, and runs `Rscript scripts/make-store.R "$RUNNER_TEMP/quarto-web/_site"`. The script writes `quarto.ragnar.store` in the working directory. The workflow uploads the versioned database first, then replaces `LATEST`.

## Verify a release asset without calling OpenAI

For a completed refresh, compare `sha` with the quarto-web commit used by the workflow. To check an asset before updating `LATEST`, replace the `sha=$(...)` assignment with the asset's short commit ID.

```sh
set -e
sha=$(gh release download store-v2 --pattern LATEST --output -)
work=$(mktemp -d)
asset="quarto.ragnar.store-$sha"
gh release download store-v2 --pattern "$asset" --dir "$work"
R_USER_CACHE_DIR="$work/cache" QUARTOHELP_STORE_URL="file://$work/$asset" \
  Rscript --vanilla - <<'RS'
quartohelp::update_store()
path <- file.path(tools::R_user_dir("quartohelp", "cache"), "quarto.ragnar.store")
store <- ragnar::ragnar_store_connect(path)
hits <- ragnar::ragnar_retrieve_bm25(store, "cross references")
DBI::dbDisconnect(store@con)
stopifnot(
  store@version == 2L, store@name == "quarto_docs",
  "https://quarto.org/docs/authoring/cross-references.html" %in% hits$origin
)
RS
```

If the database upload succeeded but the `LATEST` upload failed, verify the new database above. With publication approval, retry only the pointer update.

```sh
printf '%s\n' "$sha" > "$work/LATEST"
gh release upload store-v2 "$work/LATEST" --clobber
```
