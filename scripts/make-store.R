#!/usr/bin/env Rscript

# Build the unindexed release asset. update_store() indexes the downloaded copy.
make_store <- function(
  site,
  embed = \(x) ragnar::embed_openai(x, model = "text-embedding-3-small")
) {
  urls <- ragnar::ragnar_find_links(file.path(site, "sitemap.xml"))
  root <- "https://quarto.org/"
  stopifnot(length(urls) > 0L, startsWith(urls, root))
  paths <- file.path(site, substring(urls, nchar(root) + 1L))
  stopifnot(file.exists(paths))

  store <- ragnar::ragnar_store_create(
    "quarto.ragnar.store",
    name = "quarto_docs",
    title = "Search Quarto Docs",
    version = 2,
    embed = embed,
    overwrite = TRUE
  )
  on.exit(DBI::dbDisconnect(store@con))

  for (i in seq_along(urls)) {
    message(sprintf("[%3i/%i] ingesting: %s", i, length(urls), urls[[i]]))
    doc <- ragnar::read_as_markdown(paths[[i]], origin = urls[[i]])
    ragnar::ragnar_store_insert(store, ragnar::markdown_chunk(doc))
  }
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 1L) {
    stop("Usage: Rscript scripts/make-store.R <rendered _site directory>")
  }
  make_store(args[[1L]])
}
