module ActiveAdminTheme
  module Views
    # Other than the theme's own statuses, a tag reads its color from the host's
    # `--aat-status-<value>`, or from `color:`. The Arbre component and
    # ActiveAdmin::Views::StatusTag.html (Rails tag helpers, for the
    # `status_tag` view helper) both build from `parts`.
    module StatusTag
      # Values the theme or ActiveAdmin already color, the aliases
      # components/status_tag.css maps onto them, and names the CSS uses for its
      # own properties (--aat-status-color, -bg, -fg). An inline style would
      # beat the alias rules, so these get none.
      OWN_STATUSES = %w[
        ok published complete completed green
        warning warn orange
        error errored red danger
        info notice blue
        empty yes no unset color bg fg
      ].freeze
      COLOR = /\A(\#(\h{3,4}|\h{6}|\h{8})|[a-zA-Z]+|(rgb|hsl)a?\([\d\s.,%\/a-zA-Z-]*\))\z/

      module ClassMethods
        # The content and the attributes of a status tag, as ActiveAdmin's
        # StatusTag#build computes them plus the theme's color. The attribute
        # order follows the Arbre component's, so both paths give the same HTML.
        def parts(status, options = {})
          options = options.dup
          label = options.delete(:label)
          classes = options.delete(:class)
          color = options.delete(:color)
          status = boolean_status(status) || status
          content = label || status_label(status) if status
          value = status_value(status) if status

          attributes = options.transform_keys(&:to_sym)
          attributes[:class] = (["status-tag"] + classes.to_s.split).uniq
          attributes[:"data-status"] = value if status
          css = status_css(color, value.to_s)
          if css
            attributes[:class] << "aat-status"
            attributes[:style] = [attributes[:style], css].compact.join(";")
          end
          attributes[:class] = attributes[:class].uniq.join(" ")
          [content, attributes]
        end

        def html(status, **options)
          content, attributes = parts(status, options)
          Tag.content_tag(:span, content, attributes)
        end

        private

        def boolean_status(status)
          case status
          when true, "true" then "Yes"
          when false, "false" then "No"
          when nil then "Unset"
          end
        end

        def status_label(status)
          s = status.to_s
          I18n.t("active_admin.status_tag.#{s.downcase}", default: s.titleize) if s.present?
        end

        def status_value(status)
          status.to_s.titleize.delete(" ").underscore if status.is_a?(String) || status.is_a?(Symbol)
        end

        def status_css(color, value)
          if color
            "--aat-status-color:#{validate_color(color)}"
          elsif value.match?(/\A[a-z0-9_-]+\z/) && !OWN_STATUSES.include?(value)
            "--aat-status-color:var(--aat-status-#{value})"
          end
        end

        def validate_color(color)
          color = color.to_s.strip
          raise ArgumentError, "status_tag color must be a plain CSS color, got #{color.inspect}" unless color.match?(COLOR)

          color
        end
      end

      # Rails tag helpers without a view.
      Tag = Object.new.extend(ActionView::Helpers::TagHelper)

      # Replaces ActiveAdmin's StatusTag#build, whose logic `parts` carries.
      def build(status, options = {})
        content, attributes = self.class.parts(status, options)
        ActiveAdmin::Component.instance_method(:build).bind_call(self, content, attributes)
      end
    end

    ActiveAdmin::Views::StatusTag.extend(StatusTag::ClassMethods)
    ActiveAdmin::Views::StatusTag.prepend(StatusTag)
  end
end
