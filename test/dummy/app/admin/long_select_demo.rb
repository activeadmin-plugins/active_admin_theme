# A plain select with every time zone, about 600 options, upgraded to Tom Select.
ActiveAdmin.register_page "Long select" do
  menu false

  content do
    zones = TZInfo::Timezone.all_identifiers.map do |id|
      offset = TZInfo::Timezone.get(id).current_period.utc_total_offset
      sign = offset.negative? ? "-" : "+"
      ["#{id} (GMT#{sign}#{format("%02d:%02d", *offset.abs.divmod(3600).then { |h, s| [h, s / 60] })})", id]
    end
    panel "Time zone" do
      active_admin_form_for :zone, url: "#", html: {id: "long-select"} do |f|
        f.inputs do
          f.input :time_zone, as: :select, collection: zones
        end
      end
    end
  end
end
