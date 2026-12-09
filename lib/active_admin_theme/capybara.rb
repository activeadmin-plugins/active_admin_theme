# Capybara's accept_confirm and dismiss_confirm for the theme's styled confirm.
# Test code only; needs nothing but Capybara:
#   require "active_admin_theme/capybara"
# On a page without the styled confirm they work as before. On a page with it,
# `styled: false` expects the browser's own dialog, for code that calls
# window.confirm itself, or for a block that visits a page without it.
require "capybara"

module ActiveAdminTheme
  module CapybaraConfirm
    DIALOG = ".aat-confirm-modal:has([data-aat-styled-confirm])".freeze

    def accept_confirm(text = nil, styled: true, **options, &block)
      return super(text, **options, &block) unless styled

      aat_confirm(".aat-confirm-submit", text, options, block) { |action| super(text, **options, &action) }
    end

    def dismiss_confirm(text = nil, styled: true, **options, &block)
      return super(text, **options, &block) unless styled

      aat_confirm(".aat-confirm-cancel", text, options, block) { |action| super(text, **options, &action) }
    end

    private

    # Yields to the driver's own method when the page has no styled confirm. The
    # block may visit one that has it, so its dialog is looked for after the block.
    def aat_confirm(button, text, options, block)
      answer = ->(&action) { aat_answer_confirm(button, options[:text] || text, options[:wait], &action) }
      return answer.call(&block) if aat_styled_confirm?

      catch do |done|
        yield(proc do
          block&.call
          throw done, answer.call if aat_styled_confirm_opened?(options[:wait])
        end)
      end
    end

    def aat_styled_confirm?
      evaluate_script("document.documentElement.dataset.aatConfirms === 'styled'") == true
    rescue Capybara::NotSupportedByDriverError
      false
    end

    # Waits a second at most: the browser's dialog may have led to this page.
    def aat_styled_confirm_opened?(wait)
      !aat_browser_dialog? && aat_styled_confirm? && document.has_css?(DIALOG, wait: [wait || config.default_max_wait_time, 1].min)
    end

    # Selenium closes an open browser dialog when a script runs.
    def aat_browser_dialog?
      return false unless defined?(Capybara::Selenium::Driver) && driver.is_a?(Capybara::Selenium::Driver)

      driver.browser.switch_to.alert
      true
    rescue ::Selenium::WebDriver::Error::NoSuchAlertError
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
