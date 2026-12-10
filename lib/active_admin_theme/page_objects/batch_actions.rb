module ActiveAdminTheme
  module PageObjects
    # Batch actions with a `form:` (ActiveAdminTheme::BatchActionForm), whose
    # fields open in a confirm dialog:
    #
    #   index.batch_actions.apply("Flag Selected", with: {"Reason" => "Spam", "Notify buyer" => true})
    #   index.batch_actions.form_dialog(:flag).cancel
    module BatchActionsForm
      # With +with+, opens the action's dialog, fills it by label as
      # ConfirmDialog#fill does, and confirms it. Without, as before.
      def apply(label, with: nil)
        return super(label) if with.nil?

        dialog = form_dialog(label)
        dialog.fill(with)
        dialog.confirm
      end

      # Opens the dialog of the action labelled or named +label+.
      # @return [ConfirmDialog]
      def form_dialog(label)
        item = open_menu_item(label)
        dialog_id = item[:"data-modal-target"]
        raise ArgumentError, "batch action #{label.inspect} has no form" if dialog_id.to_s.empty?

        item.click
        dialog = ConfirmDialog.find_in(root_element.session, dialog: dialog_id).open
        # A remote_form: dialog loads its fields, or an error, from the server.
        if root_element.session.has_css?("##{dialog_id} form[data-aat-remote-form]", visible: :all, wait: false)
          root_element.session.find("##{dialog_id} #{ActiveAdminPageObjects.selector(:batch_form_loaded)}", visible: :all)
        end
        dialog
      end
    end
  end
end

ActiveAdminPageObjects::BatchActions.prepend(ActiveAdminTheme::PageObjects::BatchActionsForm)
