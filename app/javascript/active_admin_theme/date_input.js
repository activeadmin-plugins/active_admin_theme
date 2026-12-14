// Date and datetime-local inputs become ISO text fields (2026-09-12 10:30)
// whatever the browser locale, keeping their name, id and submitted value.
// A hidden native input opens the browser's picker through showPicker().
// An input with data-aat-native-date stays native.
const SELECTOR = "input[type=date]:not([data-aat-native-date]), input[type=datetime-local]:not([data-aat-native-date])"
const FORMATS = { date: "YYYY-MM-DD", "datetime-local": "YYYY-MM-DD HH:MM" }
const PATTERNS = {
  date: /^\d{4}-\d{2}-\d{2}$/,
  "datetime-local": /^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}(:\d{2}(\.\d{1,3})?)?$/
}
const ICON = '<svg aria-hidden="true" viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" d="M5.75 2a.75.75 0 0 1 .75.75V4h7V2.75a.75.75 0 0 1 1.5 0V4h.25A2.75 2.75 0 0 1 18 6.75v8.5A2.75 2.75 0 0 1 15.25 18H4.75A2.75 2.75 0 0 1 2 15.25v-8.5A2.75 2.75 0 0 1 4.75 4H5V2.75A.75.75 0 0 1 5.75 2Zm-1 5.5c-.69 0-1.25.56-1.25 1.25v6.5c0 .69.56 1.25 1.25 1.25h10.5c.69 0 1.25-.56 1.25-1.25v-6.5c0-.69-.56-1.25-1.25-1.25H4.75Z" clip-rule="evenodd"/></svg>'

const fields = new WeakMap()
const canPick = typeof HTMLInputElement !== "undefined" && "showPicker" in HTMLInputElement.prototype

const display = (value) => value.replace("T", " ")

// The native value for the text, or null when the text is no real date: the
// native input drops a value it cannot parse, such as 2026-02-30.
const nativeValue = (field, text) => {
  const value = text.trim()
  if (value === "") {
    field.native.value = ""
    return text === "" ? "" : null
  }
  if (!PATTERNS[field.kind].test(value)) return null
  field.native.value = value.replace(" ", "T")
  return field.native.value === "" ? null : field.native.value
}

const check = (field, { show } = { show: false }) => {
  const { input, native } = field
  // The browser skips the checks of a disabled or readonly field, at submit too.
  const value = input.disabled || input.readOnly ? "" : nativeValue(field, input.value)
  let message = ""
  if (value === null) {
    message = `Enter the ${field.kind === "date" ? "date" : "date and time"} as ${FORMATS[field.kind]}`
    native.value = ""
  } else if (value !== "" && !native.checkValidity()) {
    message = native.validationMessage
  }
  input.setCustomValidity(message)
  // Only the mark this script set comes off: a dialog marks an empty required field too.
  if (message && show) {
    input.setAttribute("aria-invalid", "true")
    field.marked = true
  } else if (!message && field.marked) {
    input.removeAttribute("aria-invalid")
    field.marked = false
  }
  return !message
}

const fromNative = (field, type) => {
  field.input.value = display(field.native.value)
  check(field)
  field.input.dispatchEvent(new Event(type, { bubbles: true }))
}

const openPicker = (field) => {
  const { input, native } = field
  if (input.disabled || input.readOnly) return
  if (nativeValue(field, input.value) === null) native.value = ""
  try {
    native.showPicker()
  } catch {
    input.focus()
  }
}

const upgrade = (input) => {
  if (fields.has(input) || !input.isConnected) return
  const kind = input.type
  const native = document.createElement("input")
  native.type = kind
  native.className = "aat-date-input-native"
  native.tabIndex = -1
  native.setAttribute("aria-hidden", "true")
  native.dataset.aatNativeDate = ""
  // No form owner: the form neither checks nor sends the helper input.
  native.setAttribute("form", "")
  ;["min", "max", "step"].forEach((name) => { if (input.hasAttribute(name)) native.setAttribute(name, input.getAttribute(name)) })
  // The value attribute, not only the value: it is the step base when there is no min.
  native.setAttribute("value", input.defaultValue)
  const defaultValue = display(native.value)
  const value = display(input.value)

  const wrapper = document.createElement("span")
  wrapper.className = "aat-date-input"
  input.before(wrapper)
  wrapper.append(input)

  input.type = "text"
  input.defaultValue = defaultValue
  input.value = value
  input.dataset.aatDate = kind
  input.placeholder = FORMATS[kind]
  input.autocomplete = "off"
  input.maxLength = kind === "date" ? 10 : 23
  input.title ||= FORMATS[kind]

  const field = { input, native, kind }
  fields.set(input, field)
  wrapper.append(native)
  if (canPick) {
    const button = document.createElement("button")
    button.type = "button"
    button.className = "aat-date-input-button"
    button.tabIndex = -1
    button.setAttribute("aria-label", kind === "date" ? "Choose a date" : "Choose a date and time")
    button.innerHTML = ICON
    button.addEventListener("click", () => openPicker(field))
    wrapper.append(button)
  }

  native.addEventListener("input", () => fromNative(field, "input"))
  native.addEventListener("change", () => fromNative(field, "change"))
  // Alt+Down opens the picker, as on a native date input; the button stays out of the tab order.
  input.addEventListener("keydown", (event) => {
    if (!canPick || !event.altKey || event.key !== "ArrowDown") return
    event.preventDefault()
    openPicker(field)
  })
  input.addEventListener("input", () => check(field))
  input.addEventListener("change", () => check(field, { show: true }))
  check(field, { show: input.value !== "" })
}

export const upgradeAll = (root = document) => {
  if (root.matches?.(SELECTOR)) upgrade(root)
  root.querySelectorAll?.(SELECTOR).forEach(upgrade)
}

// form.elements, so a field outside the form with a form attribute counts too.
const fieldsOf = (form) => Array.from(form.elements || []).map((input) => fields.get(input)).filter(Boolean)

if (!window.aatDateInput) {
  window.aatDateInput = true

  // Capture phase, so the check runs before rails-ujs or a dialog script sends the form.
  document.addEventListener("submit", (event) => {
    const invalid = fieldsOf(event.target).filter((field) => !check(field, { show: true }))
    if (!invalid.length) return
    event.preventDefault()
    event.stopImmediatePropagation()
    invalid[0].input.reportValidity()
  }, true)

  // A datetime goes out with the "T" the native input sends. The entries keep
  // their order: Rack groups repeated keys such as events[][starts_at] by it.
  document.addEventListener("formdata", (event) => {
    const { formData } = event
    const changes = fieldsOf(event.target)
      .filter(({ kind, input }) => kind === "datetime-local" && input.name && !input.disabled)
      .map((field) => ({ name: field.input.name, text: field.input.value, value: nativeValue(field, field.input.value) }))
      .filter(({ text, value }) => value !== null && value !== text)
    if (!changes.length) return
    const entries = Array.from(formData.entries(), ([name, value]) => ({ name, value }))
    changes.forEach(({ name, text, value }) => {
      const entry = entries.find((candidate) => !candidate.changed && candidate.name === name && candidate.value === text)
      if (entry) Object.assign(entry, { value, changed: true })
    })
    new Set(entries.map(({ name }) => name)).forEach((name) => formData.delete(name))
    entries.forEach(({ name, value }) => formData.append(name, value))
  })

  // Reset puts back the text value; the native input follows it.
  document.addEventListener("reset", (event) => {
    setTimeout(() => fieldsOf(event.target).forEach((field) => check(field)))
  })

  const start = () => {
    upgradeAll(document)
    new MutationObserver((records) => {
      records.forEach((record) => record.addedNodes.forEach((node) => { if (node.nodeType === 1) upgradeAll(node) }))
    }).observe(document.body, { childList: true, subtree: true })
  }

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start)
  else start()
  document.addEventListener("turbo:load", () => upgradeAll(document))
}
