import { storage } from "@activeadmin-plugins/active_admin_theme/storage"

// Columns chooser for index tables. When the page content has
// data-aat-column-chooser (ActiveAdminTheme.column_chooser, or
// `index column_chooser: true`), a menu in the table toolbar hides columns,
// and the theme's storage (active_admin_theme/storage) remembers them per
// index. ActiveAdmin 4 puts no column classes on the cells, so a column is
// its position, named by its header text. The selection, id and unnamed
// columns always show. The button is an icon; the attribute's value is its
// tooltip and accessible name.
const ICON = '<svg aria-hidden="true" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5"><rect x="1.75" y="2.75" width="12.5" height="10.5" rx="1.5"/><path d="M8 2.75v10.5"/></svg>'

const storageKey = () => `aat:columns:${location.pathname}`

const readHidden = async () => {
  try {
    return new Set(JSON.parse(await storage().get(storageKey())) || [])
  } catch {
    return new Set()
  }
}

const writeHidden = (hidden) => storage().set(storageKey(), JSON.stringify([...hidden]))

const fixed = (th) =>
  !th.textContent.trim() ||
  th.querySelector(".batch-actions-toggle-all") ||
  [...th.querySelectorAll("a[href]")].some((a) => /[?&]order=id_/.test(a.getAttribute("href")))

const showColumn = (table, index, show) => {
  for (const row of table.rows) {
    const cell = row.cells[index]
    if (cell) cell.hidden = !show
  }
}

const build = async (page) => {
  const table = page.querySelector(".index-as-table > .data-table")
  if (!table || page.querySelector(".aat-columns")) return
  const hidden = await readHidden()
  if (page.querySelector(".aat-columns")) return
  const headers = [...table.tHead.rows[0].cells]
  const columns = headers.map((th, index) => ({ index, name: th.textContent.trim() })).filter(({ index }) => !fixed(headers[index]))
  if (!columns.length) return

  let toolbar = page.querySelector(".index-data-table-toolbar")
  if (!toolbar) {
    toolbar = document.createElement("div")
    toolbar.className = "index-data-table-toolbar"
    table.closest(".paginated-collection").before(toolbar)
  }

  const menuId = `${table.id || "index-table"}-columns`
  const chooser = document.createElement("div")
  chooser.className = "aat-columns"
  chooser.innerHTML = `<button type="button" class="index-button aat-columns-toggle" aria-expanded="false" aria-controls="${menuId}"></button>
    <div class="aat-columns-menu" id="${menuId}" hidden></div>`
  const toggle = chooser.firstElementChild
  const menu = chooser.lastElementChild
  toggle.innerHTML = ICON
  toggle.title = page.dataset.aatColumnChooser
  toggle.setAttribute("aria-label", page.dataset.aatColumnChooser)

  for (const { index, name } of columns) {
    const label = document.createElement("label")
    const box = document.createElement("input")
    box.type = "checkbox"
    box.checked = !hidden.has(name)
    box.addEventListener("change", () => {
      showColumn(table, index, box.checked)
      box.checked ? hidden.delete(name) : hidden.add(name)
      writeHidden(hidden)
    })
    label.append(box, ` ${name}`)
    menu.append(label)
    if (!box.checked) showColumn(table, index, false)
  }

  const open = (show) => {
    menu.hidden = !show
    toggle.setAttribute("aria-expanded", String(show))
  }
  toggle.addEventListener("click", () => open(menu.hidden))
  document.addEventListener("click", (event) => {
    if (!chooser.contains(event.target)) open(false)
  })
  chooser.addEventListener("keydown", (event) => {
    if (event.key !== "Escape" || menu.hidden) return
    open(false)
    toggle.focus()
  })
  toolbar.append(chooser)
}

const init = () => document.querySelectorAll("[data-aat-column-chooser]").forEach(build)

if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init)
else init()
