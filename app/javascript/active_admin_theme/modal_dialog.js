import { element, openDialog } from "@activeadmin-plugins/active_admin_theme/dialog"

// ActiveAdmin 3's ActiveAdmin.ModalDialog(message, inputs, callback) on
// ActiveAdmin 4, which dropped it with jQuery UI. Opt-in. The dialog has the
// confirm_dialog look and opens with Flowbite's Modal.
//
// inputs maps each name to "text", "number", "textarea", "datepicker",
// "checkbox" or an Array of options (a value, or [text, value]); {} asks for
// confirmation only. OK calls callback(values) with the values ActiveAdmin 3
// sent: a ticked checkbox is "on", an unticked one is left out. The dialog is
// removed when it closes. The function returns the dialog's form.
//
// Before and after it opens, the dialog dispatches bubbling
// "aat:modal-dialog:before-open" and "aat:modal-dialog:open" events with
// detail { form, title }. With jQuery on the page, body also gets ActiveAdmin
// 3's "modal_dialog:before_open" and "modal_dialog:after_open" jQuery events,
// with the form as their argument.
const TYPES = { text: "text", number: "number", datepicker: "date", checkbox: "checkbox" }

const field = (dialogId, name, type, index) => {
  const id = `${dialogId}-field-${index}`
  const text = name.charAt(0).toUpperCase() + name.slice(1)
  let control
  if (Array.isArray(type)) {
    control = element("select", { id, name, class: "aat-confirm-input" },
      type.map((item) => Array.isArray(item) ? element("option", { value: item[1] ?? "" }, [String(item[0] ?? "")]) : element("option", {}, [String(item)])))
  } else if (type === "textarea") {
    control = element("textarea", { id, name, rows: 3, class: "aat-confirm-input" })
  } else if (type === "checkbox") {
    const box = element("input", { id, name, type: "checkbox" })
    return element("div", { class: "aat-confirm-field", "data-field-type": "boolean" }, [
      element("label", { for: id, class: "aat-confirm-check" }, [box, element("span", {}, [text])])
    ])
  } else if (TYPES[type]) {
    control = element("input", { id, name, type: TYPES[type], class: `aat-confirm-input${type === "datepicker" ? " datepicker" : ""}`, autocomplete: "off" })
    // Without a step, the browser rejects decimals.
    if (type === "number") control.step = "any"
  } else {
    throw new Error(`Unsupported input type: {${name}: ${type}}`)
  }
  return element("div", { class: "aat-confirm-field", "data-field-type": Array.isArray(type) ? "select" : type }, [
    element("label", { for: id, class: "aat-confirm-label" }, [text]),
    control
  ])
}

// jQuery's serializeObject, as ActiveAdmin 3 used it: a repeated name becomes an array.
const values = (form) => {
  const result = {}
  for (const [name, value] of new FormData(form)) {
    if (!(name in result)) result[name] = value
    else result[name] = [].concat(result[name], value)
  }
  return result
}

let count = 0

export default function ModalDialog(message, inputs, callback) {
  const id = `aat-modal-dialog-${++count}`
  const title = String(message ?? "")
  const announce = (form, name, legacy) => {
    form.dispatchEvent(new CustomEvent(name, { bubbles: true, detail: { form, title } }))
    window.jQuery?.(document.body).trigger(legacy, [window.jQuery(form)])
  }
  return openDialog({
    id,
    title,
    marker: "data-aat-modal-dialog",
    body: Object.entries(inputs || {}).map(([name, type], index) => field(id, name, type, index)),
    beforeOpen: (form) => announce(form, "aat:modal-dialog:before-open", "modal_dialog:before_open"),
    afterOpen: (form) => announce(form, "aat:modal-dialog:open", "modal_dialog:after_open"),
    result: values,
    onConfirm: (result) => callback?.(result)
  })
}

window.ActiveAdmin = Object.assign(window.ActiveAdmin || {}, { ModalDialog })
