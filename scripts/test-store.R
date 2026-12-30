#!/usr/bin/env Rscript

# Run from the repository root with quartohelp installed.
source("scripts/make-store.R")

local({
  withr::local_dir(withr::local_tempdir())
  withr::local_envvar(c(
    OPENAI_API_KEY = NA,
    R_USER_CACHE_DIR = file.path(getwd(), "cache"),
    QUARTOHELP_STORE_URL = paste0("file://", getwd(), "/quarto.ragnar.store")
  ))

  dir.create("docs/authoring", recursive = TRUE)
  writeLines(
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
      <url><loc>https://quarto.org/docs/authoring/figures.html</loc></url>
      <url><loc>https://quarto.org/docs/authoring/callouts.html</loc></url>
    </urlset>',
    "sitemap.xml"
  )
  writeLines(
    "<main><h1>Figures</h1><p>Use <code>fig-cap</code> for captions.</p></main>",
    "docs/authoring/figures.html"
  )
  writeLines(
    "<main><h1>Callouts</h1><p>Use a fenced div for a tip.</p></main>",
    "docs/authoring/callouts.html"
  )

  make_store(".", embed = \(x) cbind(1, grepl("fig-cap|illustration", x)))
  stopifnot(!dir.exists(tools::R_user_dir("quartohelp", "cache")))
  quartohelp::update_store()
  file.remove("quarto.ragnar.store")

  proto <- ellmer::chat_openai_compatible("http://127.0.0.1", model = "offline")
  chat <- quartohelp::chat_quartohelp(proto = proto, top_k = 1)
  search <- chat$get_tools()$search_quarto_docs
  result <- search("illustration")
  stopifnot(
    grepl(
      "https://quarto.org/docs/authoring/figures.html",
      result,
      fixed = TRUE
    ),
    grepl("fig-cap", result, fixed = TRUE)
  )
})
