// Where the theme keeps per-browser choices (hidden columns, remembered index
// state). The default is localStorage. To keep them elsewhere, such as on the
// server per user, set window.ActiveAdminTheme.storage before the theme's
// scripts run, to an object with get(key), set(key, value) and remove(key).
// Values are strings; each method may return a Promise.
const local = {
  get(key) {
    try {
      return localStorage.getItem(key)
    } catch {
      return null
    }
  },
  set(key, value) {
    try {
      localStorage.setItem(key, value)
    } catch {
      // Storage can be full or blocked; the choice then lasts for this page only.
    }
  },
  remove(key) {
    try {
      localStorage.removeItem(key)
    } catch {
      // As above.
    }
  }
}

export const storage = () => window.ActiveAdminTheme?.storage || local
