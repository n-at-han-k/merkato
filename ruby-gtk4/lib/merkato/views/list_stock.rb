# list_stock.rb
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

require 'cgi'

module Merkato
  module Views
    # List view for displaying stocks.
    class ListStock < Gtk::Box
      type_register

      attr_reader :current_sort

      def initialize
        super(orientation: :vertical)

        @stocks = []
        @remove_enabled = false
        @current_sort = 'alphabetical'

        @on_stock_selected = []
        @on_stock_remove_requested = []
        @on_empty_state_changed = []
        @on_add_alert_requested = []

        setup_ui
      end

      # === Sorting ===

      def sort_alphabetical
        @current_sort = 'alphabetical'
        apply_sort
      end

      def sort_by_gains
        @current_sort = 'gains'
        apply_sort
      end

      def sort_by_losses
        @current_sort = 'losses'
        apply_sort
      end

      # === Stock manipulation ===

      def append_stock(stock)
        return unless stock

        @stocks << stock
        rebuild_list
      end

      def update_stock(updated_stock)
        index = @stocks.find_index { |s| s.symbol == updated_stock.symbol }
        return false unless index

        @stocks[index] = updated_stock
        rebuild_list
        true
      end

      def remove_stock_by_symbol(symbol)
        index = @stocks.find_index { |s| s.symbol == symbol }
        return false unless index

        @stocks.delete_at(index)
        rebuild_list
        true
      end

      def clear_all
        @stocks.clear
        rebuild_list
      end

      def all_stocks
        sorted_stocks.dup
      end

      def empty?
        @stocks.empty?
      end

      # === Remove mode ===

      def remove_enabled=(enabled)
        @remove_enabled = enabled
        rebuild_list
      end

      # === Event subscriptions ===

      def on_stock_selected(&block); @on_stock_selected << block; end
      def on_stock_remove_requested(&block); @on_stock_remove_requested << block; end
      def on_empty_state_changed(&block); @on_empty_state_changed << block; end
      def on_add_alert_requested(&block); @on_add_alert_requested << block; end

      private

      def setup_ui
        # Empty state
        @empty_state = Adw::StatusPage.new
        @empty_state.icon_name = 'view-list-symbolic'
        @empty_state.title = 'No Stocks'
        @empty_state.description = 'Add stocks to your watchlist to get started'
        @empty_state.vexpand = true

        # Scrolled window with list
        @scroll = Gtk::ScrolledWindow.new
        @scroll.vexpand = true
        @scroll.hscrollbar_policy = :never

        @list_box = Gtk::ListBox.new
        @list_box.selection_mode = :single
        @list_box.add_css_class('boxed-list')
        @scroll.child = @list_box

        append(@empty_state)
        append(@scroll)

        update_state
      end

      def rebuild_list
        # Clear list
        while (row = @list_box.row_at_index(0))
          @list_box.remove(row)
        end

        # Add sorted stocks
        sorted_stocks.each do |stock|
          row = create_stock_row(stock)
          @list_box.append(row)
        end

        update_state
      end

      def sorted_stocks
        case @current_sort
        when 'alphabetical'
          @stocks.sort_by { |s| s.long_name.downcase }
        when 'gains'
          @stocks.sort_by { |s| -(s.change_pct || -Float::INFINITY) }
        when 'losses'
          @stocks.sort_by { |s| s.change_pct || Float::INFINITY }
        else
          @stocks
        end
      end

      def apply_sort
        rebuild_list
      end

      def create_stock_row(stock)
        row = Adw::ActionRow.new
        row.activatable = true
        row.instance_variable_set(:@stock_item, stock)

        # Title and subtitle
        row.title = CGI.escape_html(stock.long_name) if stock.long_name
        row.subtitle = stock.symbol if stock.symbol

        # Price box
        suffix_box = create_price_box(stock)
        row.add_suffix(suffix_box)

        # Remove button
        remove_btn = create_remove_button(stock)
        row.add_suffix(remove_btn)

        # Apply market state style
        apply_market_state_style(row, stock)

        # Click handler - open in Yahoo Finance
        row.signal_connect('activated') do
          url = "https://finance.yahoo.com/quote/#{stock.symbol}/"
          Gio::AppInfo.launch_default_for_uri(url, nil)
        end

        row
      end

      def create_price_box(stock)
        box = Gtk::Box.new(:vertical, 2)
        box.halign = :end
        box.valign = :center

        # Price label
        price_label = Gtk::Label.new
        price_label.halign = :end
        price_label.add_css_class('numeric')

        currency = stock.symbol.start_with?('^') ? '' : stock.currency
        price_label.label = format('%.2f %s', stock.price, currency)

        # Change label
        change_label = Gtk::Label.new
        change_label.halign = :end
        change_label.add_css_class('caption')

        change_pct = stock.change_pct * 100
        if stock.change >= 0
          change_label.label = format('+%.2f (%.2f%%)', stock.change, change_pct)
          change_label.add_css_class('success')
        else
          change_label.label = format('%.2f (%.2f%%)', stock.change, change_pct)
          change_label.add_css_class('error')
        end

        box.append(price_label)
        box.append(change_label)
        box
      end

      def create_remove_button(stock)
        btn = Gtk::Button.new
        btn.icon_name = 'user-trash-symbolic'
        btn.valign = :center
        btn.add_css_class('flat')
        btn.add_css_class('circular')
        btn.add_css_class('remove-button')
        btn.add_css_class('destructive-action')
        btn.tooltip_text = 'Remove from watchlist'

        btn.add_css_class('enabled') if @remove_enabled

        btn.signal_connect('clicked') do
          @on_stock_remove_requested.each { |cb| cb.call(stock) }
        end

        btn
      end

      def apply_market_state_style(row, stock)
        if stock.market_state == 'CLOSED'
          row.remove_css_class('market-opened')
          row.add_css_class('market-closed')
        else
          row.remove_css_class('market-closed')
          row.add_css_class('market-opened')
        end
      end

      def update_state
        is_empty = @stocks.empty?
        @scroll.visible = !is_empty
        @empty_state.visible = is_empty
        @on_empty_state_changed.each { |cb| cb.call(is_empty) }
      end
    end
  end
end
