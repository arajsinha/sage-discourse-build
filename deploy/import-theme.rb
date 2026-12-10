# Imports themes/sage-forum from /tmp/sage-forum, updating the existing
# "SAGE Forum" theme in place so its id and admin-side settings survive.
name = "SAGE Forum"
existing = Theme.find_by(name: name)
theme = RemoteTheme.import_theme_from_directory("/tmp/sage-forum", theme_id: existing&.id)
theme.set_default! unless SiteSetting.default_theme_id == theme.id
puts "OK id=#{theme.id} default=#{SiteSetting.default_theme_id} (#{existing ? "updated" : "created"})"
