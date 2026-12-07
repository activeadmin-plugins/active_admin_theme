# Capybara's accept_confirm and dismiss_confirm for the theme's styled confirm.
# Test code only; needs nothing but Capybara:
#   require "active_admin_theme/capybara"
# On a page without the styled confirm they work as before. On a page with it,
# `styled: false` expects the browser's own dialog, for code that calls
# window.confirm itself.
require "capybara"

module ActiveAdminTheme
  module CapybaraConfirm
    DIALOG = ".aat-confirm-modal:has([data-aat-styled-confirm])".freeze

    def accept_confirm(text = nil, styled: true, **options, &block)
      return super(text, **options, &block) unless styled && aat_styled_confirm?

      aat_answer_confirm(".aat-confirm-submit", options[:text] || text, options[:wait], &block)
    end

    def dismiss_confirm(text = nil, styled: true, **options, &block)
      return super(text, **options, &block) unless styled && aat_styled_confirm?

      aat_answer_confirm(".aat-confirm-cancel", options[:text] || text, options[:wait], &block)
    end

    private

    def aat_styled_confirm?
      evaluate_script("document.documentElement.dataset.aatConfirms === 'styled'") == true
    rescue Capybara::NotSupportedByDriverError
      false
    end

    # Looks in the document, because a `within` scope does not hold the dialog.
    def aat_answer_confirm(button, text, wait)
      yield if block_given?
      wait ||= config.default_max_wait_time
      raise Capybara::ModalNotFound, "Unable to find modal dialog" unless document.has_css?(DIALOG, wait: wait)

      dialog = document.find(:css, DIALOG)
      message = evaluate_script("arguments[0].textContent", dialog.find(".aat-confirm-title"))
      unless text.nil? || (text.is_a?(Regexp) ? message.match?(text) : message.include?(text.to_s))
        raise Capybara::ModalNotFound, "Unable to find modal dialog with #{text}, found #{message.inspect}"
      end

      dialog.find(button).click
      document.assert_no_selector(:css, DIALOG, wait: wait)
      message
    end
  end
end

Capybara::Session.prepend(ActiveAdminTheme::CapybaraConfirm)
