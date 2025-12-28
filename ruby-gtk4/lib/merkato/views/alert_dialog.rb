# alert_dialog.rb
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
    # Dialog for creating price alerts.
    class AlertDialog < Adw::Dialog
      type_register

      attr_reader :created_alert

      def initialize(stock: nil)
        super()

        @stock = stock
        @created_alert = nil
        @on_alert_created = []

        self.title = 'Create Alert'
        self.content_width = 400
        self.content_height = 350

        setup_ui

        set_stock(stock) if stock
        validate_form
      end

      def set_stock(stock)
        @stock = stock
        @symbol_entry.text = stock.symbol
        @symbol_entry.editable = false
        @stock_name_label.label = stock.long_name

        @current_price_label.label = "#{stock.currency_symbol}#{format('%.2f', stock.price)}"
        @currency_label.label = stock.currency_symbol

        validate_form
      end

      def on_alert_created(&block)
        @on_alert_created << block
      end

      private

      def setup_ui
        # Main box
        main_box = Gtk::Box.new(:vertical, 0)

        # Header bar
        header = Adw::HeaderBar.new
        header.show_end_title_buttons = false
        header.show_start_title_buttons = false

        @cancel_btn = Gtk::Button.new(label: 'Cancel')
        @cancel_btn.signal_connect('clicked') { close }
        header.pack_start(@cancel_btn)

        @create_btn = Gtk::Button.new(label: 'Create')
        @create_btn.add_css_class('suggested-action')
        @create_btn.sensitive = false
        @create_btn.signal_connect('clicked') { on_create_clicked }
        header.pack_end(@create_btn)

        main_box.append(header)

        # Content
        content_box = Gtk::Box.new(:vertical, 12)
        content_box.margin_start = 12
        content_box.margin_end = 12
        content_box.margin_top = 12
        content_box.margin_bottom = 12

        # Symbol entry
        symbol_group = Adw::PreferencesGroup.new
        symbol_row = Adw::EntryRow.new
        symbol_row.title = 'Symbol'
        @symbol_entry = symbol_row
        @symbol_entry.signal_connect('changed') { validate_form }
        symbol_group.add(symbol_row)
        content_box.append(symbol_group)

        # Stock name (read-only info)
        info_group = Adw::PreferencesGroup.new
        stock_name_row = Adw::ActionRow.new
        stock_name_row.title = 'Stock Name'
        @stock_name_label = Gtk::Label.new('—')
        stock_name_row.add_suffix(@stock_name_label)
        info_group.add(stock_name_row)

        current_price_row = Adw::ActionRow.new
        current_price_row.title = 'Current Price'
        @current_price_label = Gtk::Label.new('—')
        current_price_row.add_suffix(@current_price_label)
        info_group.add(current_price_row)
        content_box.append(info_group)

        # Alert type
        type_group = Adw::PreferencesGroup.new
        @type_row = Adw::ComboRow.new
        @type_row.title = 'Alert Type'
        @type_row.model = Gtk::StringList.new(['Price goes above', 'Price goes below'])
        @type_row.selected = 0
        type_group.add(@type_row)
        content_box.append(type_group)

        # Target price
        price_group = Adw::PreferencesGroup.new
        price_row = Adw::ActionRow.new
        price_row.title = 'Target Price'

        price_box = Gtk::Box.new(:horizontal, 6)
        @currency_label = Gtk::Label.new('$')
        price_box.append(@currency_label)

        @target_price_entry = Gtk::Entry.new
        @target_price_entry.placeholder_text = '0.00'
        @target_price_entry.input_purpose = :number
        @target_price_entry.signal_connect('changed') { validate_form }
        price_box.append(@target_price_entry)

        price_row.add_suffix(price_box)
        price_group.add(price_row)
        content_box.append(price_group)

        main_box.append(content_box)

        self.child = main_box
      end

      def validate_form
        symbol = @symbol_entry.text.strip
        price_text = @target_price_entry.text.strip

        has_symbol = !symbol.empty?
        has_valid_price = false

        begin
          if !price_text.empty?
            price = Float(price_text)
            has_valid_price = price > 0
          end
        rescue ArgumentError
          # Invalid number
        end

        @create_btn.sensitive = has_symbol && has_valid_price
        has_symbol && has_valid_price
      end

      def on_create_clicked
        return unless validate_form

        symbol = @symbol_entry.text.strip.upcase
        target_price = Float(@target_price_entry.text.strip)
        alert_type = @type_row.selected == 0 ? 'above' : 'below'

        alert = Models::Alert.new(
          symbol: symbol,
          alert_type: alert_type,
          target_price: target_price,
          enabled: true
        )

        puts "Alert created: #{alert}"
        @created_alert = alert
        @on_alert_created.each { |cb| cb.call(alert) }
        close
      end
    end
  end
end
