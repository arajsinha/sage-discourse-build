# Idempotent install of the SAGE Forum theme. Runs after migrations on deploy.
# Imports the theme from the repo directory into whatever record already carries
# the name (so re-runs update in place rather than duplicating), then makes it
# the site default along with its colour scheme.
#
# Usage: bin/rails runner sage/ops/install_theme.rb

THEME_NAME = "SAGE Forum"
THEME_DIR = Rails.root.join("themes", "sage-forum").to_s

existing = Theme.find_by(name: THEME_NAME)

theme =
  RemoteTheme.import_theme_from_directory(THEME_DIR, theme_id: existing&.id)

theme.set_default!

scheme = theme.color_schemes.first
if scheme
  theme.update!(color_scheme_id: scheme.id)
  scheme.update!(user_selectable: true)
end

puts "SAGE Forum theme installed (id=#{theme.id}, default=#{theme.default?}, " \
       "color_scheme_id=#{theme.color_scheme_id.inspect})"
