# application.rb
#
# Copyright 2025 Flavio de Vasconcellos Correa
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.
#
# SPDX-License-Identifier: GPL-3.0-or-later

module Merkato
  # The main application singleton class.
  class Application < Adw::Application
    def initialize
      super(application_id: APP_ID, flags: Gio::ApplicationFlags::DEFAULT_FLAGS)

      signal_connect('activate') { on_activate }
      signal_connect('startup') { on_startup }
    end

    private

    def on_startup
      # Create actions
      create_action('quit', proc { quit }) do |action|
        set_accels_for_action('app.quit', ['<Primary>q'])
      end

      create_action('about', proc { on_about_action })
      create_action('preferences', proc { on_preferences_action })
      create_action('show-alerts', proc { on_show_alerts_action })

      set_accels_for_action('win.refresh', ['F5'])

      # Load CSS
      load_css
    end

    def on_activate
      win = active_window || Window.new(application: self)
      win.present
    end

    def on_about_action
      about = Adw::AboutDialog.new
      about.application_name = 'Merkato'
      about.application_icon = 'com.ekonomikas.merkato'
      about.developer_name = 'Flavio de Vasconcellos Correa'
      about.version = VERSION
      about.developers = ['Flavio de Vasconcellos Correa <flavio.vcorrea@ufpel.edu.br>']
      about.copyright = '© 2025 Flavio de Vasconcellos Correa'
      about.license_type = Gtk::License::GPL_3_0
      about.website = 'https://github.com/sheep-farm/merkato'
      about.issue_url = 'https://github.com/sheep-farm/merkato/issues'
      about.comments = 'A financial markets tracker for stocks, currencies, and cryptocurrencies.'
      about.translator_credits = 'Ruby GTK4 Port'
      about.present(active_window)
    end

    def on_preferences_action
      puts 'app.preferences action activated'
    end

    def on_show_alerts_action
      win = active_window || Window.new(application: self)
      win.present
      win.show_alerts_view
    end

    def create_action(name, callback)
      action = Gio::SimpleAction.new(name, nil)
      action.signal_connect('activate') { |_action, _param| callback.call }
      add_action(action)
      yield action if block_given?
    end

    def load_css
      css_path = File.join(Merkato.data_path, 'style.css')
      return unless File.exist?(css_path)

      provider = Gtk::CssProvider.new
      provider.load_from_path(css_path)

      Gtk::StyleContext.add_provider_for_display(
        Gdk::Display.default,
        provider,
        Gtk::STYLE_PROVIDER_PRIORITY_APPLICATION
      )
    end
  end
end
