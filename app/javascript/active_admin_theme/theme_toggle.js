// Loaded by default through ActiveAdminTheme.javascripts.
// The header's .dark-mode-toggle cycles auto, light and dark, as in theme 3.x.
// Auto removes localStorage "theme", so ActiveAdmin's head script and its
// dark_mode_toggle follow the OS, live. ActiveAdmin's own click handler only
// flips light and dark, so this one stops the click before it gets there.
const KEY = "theme"
const NEXT = { auto: "light", light: "dark", dark: "auto" }
const media = window.matchMedia("(prefers-color-scheme: dark)")
let current = null

const read = () => {
  try { return localStorage.getItem(KEY) } catch { return null }
}
const write = (value) => {
  try { value ? localStorage.setItem(KEY, value) : localStorage.removeItem(KEY) } catch {}
}
const normalise = (value) => (value === "light" || value === "dark" ? value : "auto")
const mode = () => (current ??= normalise(read()))

const apply = () => {
  const dark = mode() === "dark" || (mode() === "auto" && media.matches)
  document.documentElement.classList.toggle("dark", dark)
}

const refresh = () => {
  document.querySelectorAll(".dark-mode-toggle").forEach((button) => {
    const label = button.dataset[`aatLabel${mode()[0].toUpperCase()}${mode().slice(1)}`]
    button.dataset.aatThemeMode = mode()
    if (label) {
      button.title = label
      button.setAttribute("aria-label", label)
    }
  })
}

window.addEventListener("click", (event) => {
  if (!event.target.closest?.(".dark-mode-toggle")) return
  event.stopPropagation()
  current = NEXT[mode()]
  write(current === "auto" ? null : current)
  apply()
  refresh()
}, true)

window.addEventListener("storage", (event) => {
  if (event.key !== KEY && event.key !== null) return
  current = null
  apply()
  refresh()
})

media.addEventListener("change", () => {
  if (mode() === "auto") apply()
})

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", refresh)
} else {
  refresh()
}
