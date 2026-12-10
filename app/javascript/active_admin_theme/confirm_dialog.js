// Focus and validation for the confirm_dialog component. Flowbite's modal
// already opens, closes (Cancel, Escape, backdrop) and sets the dialog ARIA
// attributes; this adds what it lacks: focus into the dialog and back to the
// trigger, a Tab loop, a reset on close, and invalid-field marking. Listeners
// sit on document, so it works for dialogs rendered at any time.
// When a dialog opens it dispatches a bubbling "aat:confirm-dialog:open" event on
// the dialog, with detail { dialog, trigger }.
// A batch action's form dialog (ActiveAdminTheme::BatchActionForm) opens from
// here: its menu item first dispatches a bubbling, cancelable
// "aat:batch-form:open" with detail { action, ids, dialog, open, remote, url }. A
// listener that cancels it, such as to check the selection on the server, calls open() later.
// A `remote_form:` dialog posts the keys to its form action on each open, shows
// the fields it returns and then dispatches "aat:batch-form:load" with detail
// { action, ids, dialog }. Its fields reach the batch action as nested JSON.
const FOCUSABLE = [
  "a[href]", "area[href]", "button:not([disabled])", "input:not([type=hidden]):not([disabled])",
  "select:not([disabled])", "textarea:not([disabled])", "summary", "iframe", "[contenteditable]:not([contenteditable=false])",
  "[tabindex]"
].map((selector) => `${selector}:not([tabindex^="-"])`).join(", ")
const openers = new WeakMap()

const reset = (dialog) => {
  const form = dialog.querySelector("form")
  if (form.matches("[data-aat-remote-form]")) {
    // The next open loads the fields again, for the selection of that time.
    loads.delete(form)
    form.querySelector(".aat-confirm-body").replaceChildren()
  }
  form.reset()
  dialog.querySelectorAll("input, select, textarea").forEach((field) => {
    field.setCustomValidity("")
    field.removeAttribute("aria-invalid")
  })
}

const watchClose = (dialog) => {
  const observer = new MutationObserver(() => {
    if (dialog.getAttribute("aria-hidden") !== "true") return
    observer.disconnect()
    reset(dialog)
    openers.get(dialog)?.focus()
  })
  observer.observe(dialog, { attributes: true, attributeFilter: ["aria-hidden"] })
}

const opened = (dialog, trigger) => {
  openers.set(dialog, trigger)
  watchClose(dialog)
  // Flowbite's own click listener on the trigger shows the dialog first; wait a tick so it is visible.
  setTimeout(() => {
    // Listeners may fill or add fields, so the event goes out before the focus moves.
    dialog.dispatchEvent(new CustomEvent("aat:confirm-dialog:open", { bubbles: true, detail: { dialog, trigger } }))
    const first = dialog.querySelector(".aat-confirm-body :is(input, select, textarea):not([type=hidden])") || dialog.querySelector(".aat-confirm-cancel")
    first.focus()
  })
}

document.addEventListener("click", (event) => {
  // The component's own button, or any element that opens the dialog by id.
  const trigger = event.target.closest("[data-modal-show], [data-modal-toggle]")
  const dialog = trigger && document.getElementById(trigger.dataset.modalShow || trigger.dataset.modalToggle)
  if (dialog?.matches(".aat-confirm-modal")) opened(dialog, trigger)
})

document.addEventListener("click", (event) => {
  const item = event.target.closest("[data-aat-batch-form]")
  const dialog = item && document.getElementById(item.dataset.aatBatchForm)
  if (!dialog) return
  const ids = [...document.querySelectorAll(".batch-actions-resource-selection:checked")].map((box) => box.value)
  const form = dialog.querySelector("form[data-aat-remote-form]")
  const open = () => {
    // A later open() must submit to its own action, not the one clicked since.
    const field = document.getElementById("batch_action")
    if (field) field.value = item.dataset.action
    const menu = item.closest(".batch-actions-dropdown-menu[id]")
    if (menu) window.FlowbiteInstances?.getInstance("Dropdown", menu.id)?.hide()
    window.FlowbiteInstances.getInstance("Modal", dialog.id).show()
    opened(dialog, item)
    markEdges(dialog.querySelector("form[data-batch-action-form]"))
    if (form) loadFields(form, { action: item.dataset.action, ids, dialog })
  }
  const detail = { action: item.dataset.action, ids, dialog, open, remote: !!form, url: form?.dataset.aatRemoteForm }
  if (item.dispatchEvent(new CustomEvent("aat:batch-form:open", { bubbles: true, cancelable: true, detail }))) open()
})

// ActiveAdmin's batch script keeps one value per field name. As its submit goes
// out, the fields that hold several values are sent as arrays instead. Inputs
// that another script wrote are left alone.
let batchForm = null

const batchInputs = (form) => {
  const data = new FormData(form)
  const multiple = new Set([...form.elements].filter((el) => el.matches("select[multiple]")).map((el) => el.name))
  return Object.fromEntries([...data].map(([name, value]) => [name, name.endsWith("[]") || multiple.has(name) ? data.getAll(name) : value]))
}

document.addEventListener("submit", (event) => {
  if (event.target.matches("form[data-batch-action-form]")) batchForm = event.target
}, true)

document.addEventListener("formdata", (event) => {
  if (event.target.id !== "collection_selection" || !batchForm) return
  const stock = JSON.stringify(Object.fromEntries(new FormData(batchForm)))
  if (event.formData.get("batch_action_inputs") !== stock) return
  const inputs = batchForm.matches("[data-aat-remote-form]") ? nestedInputs(batchForm) : batchInputs(batchForm)
  event.formData.set("batch_action_inputs", JSON.stringify(inputs))
}, true)

// Remote batch forms (BatchActionForm remote_form:).
const loads = new WeakMap()

// The batch_action_inputs[...] fields as nested objects, by Rack's rules: a[b]
// nests, a trailing [] collects an array, and the last value of a name wins.
// Objects without a prototype take any key, such as __proto__, as data.
const nestedInputs = (form) => {
  const root = Object.create(null)
  for (const [name, value] of new FormData(form)) {
    const match = name.match(/^batch_action_inputs((?:\[[^\[\]]*\])+)$/)
    if (!match || typeof value !== "string") continue
    const keys = [...match[1].matchAll(/\[([^\[\]]*)\]/g)].map((part) => part[1])
    const list = keys[keys.length - 1] === ""
    if (list) keys.pop()
    if (!keys.length || keys.includes("")) continue
    let node = root
    for (const key of keys.slice(0, -1)) {
      if (typeof node[key] !== "object" || Array.isArray(node[key]) || node[key] === null) node[key] = Object.create(null)
      node = node[key]
    }
    const leaf = keys[keys.length - 1]
    if (list) {
      if (!Array.isArray(node[leaf])) node[leaf] = []
      node[leaf].push(value)
    } else {
      node[leaf] = value
    }
  }
  return root
}

// POSTs the selected keys, and the inputs when given, to the form action, with
// the index query so its filters and scope apply.
const postForm = (form, ids, inputs) => {
  const body = new URLSearchParams()
  ids.forEach((id) => body.append("collection_selection[]", id))
  if (inputs) body.append("batch_action_inputs", JSON.stringify(inputs))
  const token = document.querySelector("meta[name=csrf-token]")?.content
  return fetch(form.dataset.aatRemoteForm + window.location.search, {
    method: "POST", body, credentials: "same-origin",
    headers: { Accept: "text/html", "X-Requested-With": "XMLHttpRequest", ...(token ? { "X-CSRF-Token": token } : {}) }
  })
}

const setBusy = (form, busy) => {
  if (busy) form.setAttribute("aria-busy", "true")
  else form.removeAttribute("aria-busy")
  form.querySelector(".aat-confirm-submit").disabled = busy || !form.querySelector("[data-aat-batch-form-fields]")
}

// A message above the fields, or in place of them when there are none.
// Marks the edges of a batch form's body that have more fields past them.
const markEdges = (form) => {
  const body = form?.querySelector(":scope > .aat-confirm-body")
  if (!body) return
  const below = body.scrollHeight - body.clientHeight - body.scrollTop
  form.toggleAttribute("data-aat-more-above", body.scrollTop > 1)
  form.toggleAttribute("data-aat-more-below", below > 1)
}

document.addEventListener("scroll", (event) => {
  if (event.target.matches?.("form[data-batch-action-form] > .aat-confirm-body")) markEdges(event.target.parentElement)
}, true)
window.addEventListener("resize", () => {
  document.querySelectorAll(".aat-confirm-modal.flex form[data-batch-action-form]").forEach(markEdges)
})

const showError = (form, text, retry) => {
  const body = form.querySelector(".aat-confirm-body")
  body.querySelector(".aat-batch-form-error")?.remove()
  const box = document.createElement("div")
  box.className = "aat-batch-form-error"
  box.setAttribute("role", "alert")
  box.textContent = text
  if (retry) {
    const button = document.createElement("button")
    button.type = "button"
    button.className = "aat-batch-form-retry"
    button.textContent = form.dataset.aatRetryText
    button.addEventListener("click", retry)
    box.append(" ", button)
  }
  body.prepend(box)
  body.scrollTop = 0
  markEdges(form)
}

const showFields = (form, html, detail) => {
  const body = form.querySelector(".aat-confirm-body")
  body.innerHTML = html
  form.toggleAttribute("data-aat-loaded", true)
  markEdges(form)
  detail.dialog.dispatchEvent(new CustomEvent("aat:batch-form:load", { bubbles: true, detail }))
  body.querySelector("input:not([type=hidden]), select, textarea")?.focus()
}

// Each open loads the fields again; a reply to an earlier open is dropped.
const loadFields = async (form, detail) => {
  const load = {}
  loads.set(form, load)
  const body = form.querySelector(".aat-confirm-body")
  const status = document.createElement("p")
  status.className = "aat-batch-form-loading"
  status.textContent = form.dataset.aatLoadingText
  body.replaceChildren(status)
  form.removeAttribute("data-aat-loaded")
  markEdges(form)
  setBusy(form, true)
  const retry = () => loadFields(form, detail)
  try {
    const response = await postForm(form, detail.ids)
    const text = await response.text()
    if (loads.get(form) !== load) return
    status.remove()
    if (response.status === 200) showFields(form, text, detail)
    else if (response.status === 422) showError(form, text)
    else showError(form, form.dataset.aatFailedText, retry)
  } catch {
    if (loads.get(form) !== load) return
    status.remove()
    showError(form, form.dataset.aatFailedText, retry)
  }
  setBusy(form, false)
}

// With data-aat-validate, OK posts the inputs to the form action first: 204
// submits the batch, 422 shows the message, 200 replaces the fields.
document.addEventListener("submit", async (event) => {
  const form = event.target
  if (!form.matches?.("form[data-aat-remote-form]")) return
  if (form.hasAttribute("data-aat-validated")) {
    form.removeAttribute("data-aat-validated")
    return
  }
  if (!form.querySelector("[data-aat-batch-form-fields][data-aat-validate]")) return
  event.preventDefault()
  event.stopImmediatePropagation()
  const load = loads.get(form)
  const dialog = form.closest(".aat-confirm-modal")
  const ids = [...document.querySelectorAll(".batch-actions-resource-selection:checked")].map((box) => box.value)
  setBusy(form, true)
  try {
    const response = await postForm(form, ids, nestedInputs(form))
    const text = await response.text()
    if (loads.get(form) !== load) return
    setBusy(form, false)
    if (response.status === 204) {
      form.toggleAttribute("data-aat-validated", true)
      form.requestSubmit()
    } else if (response.status === 422) {
      showError(form, text)
    } else if (response.status === 200) {
      showFields(form, text, { action: document.getElementById("batch_action")?.value, ids, dialog })
    } else {
      showError(form, form.dataset.aatFailedText)
    }
  } catch {
    if (loads.get(form) !== load) return
    setBusy(form, false)
    showError(form, form.dataset.aatFailedText)
  }
}, true)

document.addEventListener("keydown", (event) => {
  if (event.key !== "Tab") return
  const dialog = event.target.closest?.(".aat-confirm-modal")
  if (!dialog) return
  const items = [...dialog.querySelectorAll(FOCUSABLE)].filter((el) => el.getClientRects().length)
  const first = items[0]
  const last = items[items.length - 1]
  if (event.shiftKey && (event.target === first || event.target === dialog)) {
    event.preventDefault()
    last.focus()
  } else if (!event.shiftKey && event.target === last) {
    event.preventDefault()
    first.focus()
  }
})

// The browser's own validation blocks the submit; these only mark the fields.
document.addEventListener("invalid", (event) => {
  if (event.target.closest(".aat-confirm-form")) event.target.setAttribute("aria-invalid", "true")
}, true)

document.addEventListener("input", (event) => {
  const field = event.target
  if (!field.closest?.(".aat-confirm-form")) return
  // A required text field must not pass on spaces alone.
  if (field.required && field.matches("input[type=text], textarea")) {
    field.setCustomValidity(field.value.trim() ? "" : field.dataset.blankMessage || "Required")
  }
  if (field.validity.valid) field.removeAttribute("aria-invalid")
})
