# search_stock.rb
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
  module Views
    # Stock search widget.
    # Contains an entry field and search button.
    class SearchStock < Gtk::Box
      type_register

      def initialize
        super(orientation: :horizontal, spacing: 6)

        @on_activate = []
        @on_changed = []

        setup_ui
        setup_signals
        update_button_state
      end

      def text
        @entry.text
      end

      def text=(value)
        @entry.text = value
      end

      def clear_entry
        self.text = ''
      end

      def freeze(frozen = true)
        @entry.sensitive = !frozen
        @button.sensitive = !frozen && !@entry.text.empty? if frozen
        update_button_state unless frozen
      end

      def focus_entry
        @entry.grab_focus
      end

      def select_all
        @entry.select_region(0, -1)
      end

      # Event subscriptions
      def on_activate(&block)
        @on_activate << block
      end

      def on_changed(&block)
        @on_changed << block
      end

      private

      def setup_ui
        # Search entry
        @entry = Gtk::Entry.new
        @entry.hexpand = true
        @entry.placeholder_text = 'Enter stock symbols (e.g., AAPL, GOOGL)'
        append(@entry)

        # Search button
        @button = Gtk::Button.new(label: 'Add')
        @button.add_css_class('suggested-action')
        append(@button)
      end

      def setup_signals
        @entry.signal_connect('activate') { on_activate_callback }
        @entry.signal_connect('changed') { on_changed_callback }
        @button.signal_connect('clicked') { on_activate_callback }
      end

      def on_activate_callback
        text = @entry.text.strip
        return if text.empty?

        @on_activate.each { |cb| cb.call(text) }
      end

      def on_changed_callback
        @on_changed.each { |cb| cb.call(@entry.text) }
        update_button_state
      end

      def update_button_state
        @button.sensitive = !@entry.text.empty?
      end
    end
  end
end
