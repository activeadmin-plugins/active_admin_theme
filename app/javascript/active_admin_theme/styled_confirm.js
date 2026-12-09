import Rails from "@rails/ujs"
import { confirmConfig, openDialog } from "@activeadmin-plugins/active_admin_theme/dialog"

// Every data-confirm that rails-ujs handles asks in a dialog with the
// confirm_dialog look, not in the browser's own. rails-ujs wants its answer at
// once, so the first answer is no, which stops the event; Confirm repeats the
// event, and then the answer is yes. ActiveAdminTheme.styled_confirm = false
// keeps the browser's dialog.
const CHANGE = "select, textarea, input:not([type=submit], [type=image], [type=button], [type=reset])"
let confirmed = null
let submitter = null
let count = 0
let opened = null
let answeredAt = -Infinity

// The button that submits a form with its own data-confirm, so that its name and value are sent.
document.addEventListener("submit", (event) => { submitter = event.submitter }, true)

// The second click of a double-click on the link must not answer the dialog,
// and one on Confirm must not reach the page below it.
window.addEventListener("click", (event) => {
  if (event.detail < 2) return
  if (opened?.isConnected ? opened.contains(event.target) : performance.now() - answeredAt < 500) {
    event.preventDefault()
    event.stopImmediatePropagation()
  }
}, true)

const repeat = (target, button) => {
  // A link that left the page has no rails-ujs listener, so a click would ignore its data-method.
  if (!target.isConnected) return
  confirmed = target
  try {
    if (target.matches("form")) target.requestSubmit(button?.form === target ? button : null)
    else if (target.matches(CHANGE)) target.dispatchEvent(new Event("change", { bubbles: true }))
    else target.click()
  } finally {
    confirmed = null
  }
}

const styledConfirm = (message, target) => {
  if (confirmed && confirmed === target) return true
  if (!target || !window.Modal) return window.confirm(message)
  const button = submitter
  const form = openDialog({
    id: `aat-styled-confirm-${++count}`,
    title: message,
    marker: "data-aat-styled-confirm",
    onConfirm: () => {
      answeredAt = performance.now()
      repeat(target, button)
    }
  })
  opened = form.closest(".aat-confirm-modal")
  // Enter held down on a link must not also press Confirm, which has the focus.
  form.addEventListener("keydown", (event) => { if (event.repeat && event.key === "Enter") event.preventDefault() })
  return false
}

if (confirmConfig().styled !== false) {
  Rails.confirm = styledConfirm
  // Tells the Capybara support (active_admin_theme/capybara) which dialog to expect.
  document.documentElement.setAttribute("data-aat-confirms", "styled")
}
