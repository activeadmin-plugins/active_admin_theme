module ActiveAdminTheme
  # Marks the column that `id_column` builds, so the columns chooser keeps it
  # showing whatever its title, primary key or `sortable:` option.
  module IdColumn
    def id_column(*)
      @aat_id_column = true
      super
    ensure
      @aat_id_column = false
    end

    def column(*args, &)
      if @aat_id_column
        @aat_id_column = false
        options = args.extract_options!
        args << options.merge(class: [options[:class], "aat-id-column"].compact.join(" "))
      end
      super
    end
  end
end

ActiveAdmin::Views::IndexAsTable::IndexTableFor.prepend ActiveAdminTheme::IdColumn
