// A dialog built in the browser with the confirm_dialog look, for
// styled_confirm and modal_dialog. It opens with Flowbite's Modal and is
// removed when it closes.
export const confirmConfig = () => {
  try {
    return JSON.parse(document.getElementById("active-admin-theme-config")?.textContent || "{}").confirmDialog || {}
  } catch {
    return {}
  }
}

export const element = (tag, attributes = {}, children = []) => {
  const node = document.createElement(tag)
  for (const [name, value] of Object.entries(attributes)) node.setAttribute(name, value)
  node.append(...children)
  return node
}

// Marks the edges of a dialog body that have more content past them, for the
// shadows under the title and over the buttons.
export const markEdges = (form) => {
  const body = form?.querySelector(":scope > .aat-confirm-body")
  if (!body) return
  form.toggleAttribute("data-aat-more-above", body.scrollTop > 1)
  form.toggleAttribute("data-aat-more-below", body.scrollHeight - body.clientHeight - body.scrollTop > 1)
}

if (!window.aatDialogEdges) {
  window.aatDialogEdges = true
  document.addEventListener("scroll", (event) => {
    if (event.target.matches?.(".aat-confirm-form > .aat-confirm-body")) markEdges(event.target.parentElement)
  }, true)
  window.addEventListener("resize", () => {
    document.querySelectorAll(".aat-confirm-modal.flex .aat-confirm-form").forEach(markEdges)
  })
}

// Confirm closes the dialog and calls onConfirm with result(form), read before
// it closes. The form carries the marker attribute and is returned.
export const openDialog = ({ id, title, marker, body = [], beforeOpen, afterOpen, result, onConfirm }) => {
  const { confirm = "Confirm", cancel = "Cancel" } = confirmConfig().texts || {}
  const form = element("form", { class: "aat-confirm-form", [marker]: "" }, [
    element("h2", { id: `${id}-title`, class: "aat-confirm-title" }, [title]),
    element("div", { class: "aat-confirm-body" }, body),
    element("div", { class: "aat-confirm-actions" }, [
      element("button", { type: "submit", class: "aat-confirm-submit" }, [confirm]),
      element("button", { type: "button", class: "aat-confirm-cancel" }, [cancel])
    ])
  ])
  const dialog = element("div", {
    id, class: "aat-confirm-modal hidden", tabindex: "-1", role: "dialog", "aria-modal": "true",
    "aria-hidden": "true", "aria-labelledby": `${id}-title`
  }, [element("div", { class: "aat-confirm-panel" }, [form])])
  document.body.append(dialog)

  const opener = document.activeElement
  const modal = new window.Modal(dialog, {
    backdrop: "dynamic",
    closable: true,
    onHide: () => {
      dialog.remove()
      window.FlowbiteInstances?.removeInstance("Modal", id)
      opener?.focus?.()
    }
  }, { id, override: true })
  form.addEventListener("submit", (event) => {
    event.preventDefault()
    const value = result?.(form)
    modal.hide()
    onConfirm(value)
  })
  form.querySelector(".aat-confirm-cancel").addEventListener("click", () => modal.hide())

  beforeOpen?.(form)
  modal.show()
  afterOpen?.(form)
  markEdges(form)
  const first = form.querySelector(".aat-confirm-body :is(input, select, textarea)") || form.querySelector(".aat-confirm-submit")
  first.focus()
  return form
}
