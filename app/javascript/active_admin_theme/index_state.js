import { storage } from "@activeadmin-plugins/active_admin_theme/storage"

// Remembered index state. When the page content has data-aat-remember-state
// (ActiveAdminTheme.remember_index_state, or `index remember_state: true`),
// the filters, sort, scope and page size of an index are saved per path, and
// a visit to the bare path, such as from the menu, restores them. A page
// with flash messages neither saves nor restores, because a restore would
// reload the page and lose them. Clear Filters also clears the saved filters.
const TRACKED = /^(q\[|order$|scope$|per_page$)/

const key = () => `aat:index:${location.pathname}`

const tracked = (search) => {
  const params = new URLSearchParams(search)
  for (const name of [...params.keys()]) if (!TRACKED.test(name)) params.delete(name)
  return params
}

const save = (params) => {
  const value = params.toString()
  return value ? storage().set(key(), value) : storage().remove(key())
}

const page = () => document.querySelector("[data-aat-remember-state]")

const init = async () => {
  if (!page() || document.querySelector(".aat-flash")) return
  if (location.search === "") {
    const saved = await storage().get(key())
    if (saved) {
      location.replace(`${location.pathname}?${saved}`)
      return
    }
  }
  save(tracked(location.search))
}

// Runs before ActiveAdmin's own handler, which reloads without the filters.
// A storage whose write returns a Promise gets that reload only after the
// write, so the bare index can't restore the old filters.
document.addEventListener("click", async (event) => {
  if (!page() || !event.target.closest(".filters-form-clear")) return
  const params = tracked(location.search)
  for (const name of [...params.keys()]) if (name.startsWith("q[")) params.delete(name)
  const saved = save(params)
  if (typeof saved?.then !== "function") return
  event.preventDefault()
  event.stopImmediatePropagation()
  try {
    await saved
  } finally {
    const search = new URLSearchParams(location.search)
    for (const name of [...search.keys()]) if (/^(q\[|page|utf8|commit)/.test(name)) search.delete(name)
    location.search = search.toString()
  }
}, true)

if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init)
else init()
