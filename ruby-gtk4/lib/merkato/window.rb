# window.rb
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

require 'time'

module Merkato
  # Main application window.
  class Window < Adw::ApplicationWindow
    def initialize(application:)
      super(application: application)

      self.title = 'Merkato'
      self.default_width = 1000
      self.default_height = 700

      @controller = Controllers::StockController.new(update_interval: 60)
      @category_model = Models::CategoryModel.new

      setup_ui
      connect_controller_signals
      connect_ui_signals
      create_actions

      initialize_app
    end

    def show_alerts_view
      @view_stack.visible_child_name = 'alerts'
    end

    private

    def setup_ui
      # Main box
      main_box = Gtk::Box.new(:vertical, 0)

      # Header bar
      @header = Adw::HeaderBar.new
      @header.title_widget = create_title_widget

      # Left side buttons
      @sidebar_toggle = Gtk::ToggleButton.new
      @sidebar_toggle.icon_name = 'sidebar-show-symbolic'
      @sidebar_toggle.active = true
      @header.pack_start(@sidebar_toggle)

      # Right side buttons
      @trash_toggle = Gtk::ToggleButton.new
      @trash_toggle.icon_name = 'user-trash-symbolic'
      @trash_toggle.tooltip_text = 'Remove mode'
      @trash_toggle.visible = false
      @header.pack_end(@trash_toggle)

      # View switcher
      @view_switcher = Adw::ViewSwitcher.new
      @view_switcher.policy = :wide
      @header.pack_end(@view_switcher)

      # Sort menu
      sort_menu = create_sort_menu
      sort_btn = Gtk::MenuButton.new
      sort_btn.icon_name = 'view-sort-ascending-symbolic'
      sort_btn.menu_model = sort_menu
      @header.pack_end(sort_btn)

      # Refresh button
      refresh_btn = Gtk::Button.new
      refresh_btn.icon_name = 'view-refresh-symbolic'
      refresh_btn.action_name = 'win.refresh'
      @header.pack_end(refresh_btn)

      main_box.append(@header)

      # Toast overlay
      @toast_overlay = Adw::ToastOverlay.new

      # Split view (sidebar + content)
      @split_view = Adw::OverlaySplitView.new
      @split_view.show_sidebar = true

      # Sidebar
      sidebar_box = Gtk::Box.new(:vertical, 0)
      sidebar_header = Adw::HeaderBar.new
      sidebar_header.show_end_title_buttons = false
      sidebar_header.title_widget = Gtk::Label.new('Categories')
      sidebar_box.append(sidebar_header)

      sidebar_scroll = Gtk::ScrolledWindow.new
      sidebar_scroll.vexpand = true
      @category_list = Gtk::ListBox.new
      @category_list.selection_mode = :single
      @category_list.add_css_class('navigation-sidebar')
      populate_category_sidebar
      sidebar_scroll.child = @category_list
      sidebar_box.append(sidebar_scroll)

      @split_view.sidebar = sidebar_box

      # Content area with view stack
      content_box = Gtk::Box.new(:vertical, 0)

      # Search widget
      @search_stock = Views::SearchStock.new
      @search_stock.margin_start = 12
      @search_stock.margin_end = 12
      @search_stock.margin_top = 6
      @search_stock.margin_bottom = 6
      content_box.append(@search_stock)

      # Spinner
      @spinner = Gtk::Spinner.new
      @spinner.halign = :center
      content_box.append(@spinner)

      # View stack
      @view_stack = Adw::ViewStack.new
      @view_stack.vexpand = true

      # List view
      @list_stock = Views::ListStock.new
      @view_stack.add_titled(@list_stock, 'list', 'List')
      @view_stack.get_page(@list_stock).icon_name = 'view-list-symbolic'

      # Heatmap view
      @heatmap_view = Views::HeatmapView.new
      @view_stack.add_titled(@heatmap_view, 'heatmap', 'Heatmap')
      @view_stack.get_page(@heatmap_view).icon_name = 'view-grid-symbolic'

      # Alerts view
      @alerts_view = Views::AlertsView.new(alert_manager: @controller.alert_manager)
      @view_stack.add_titled(@alerts_view, 'alerts', 'Alerts')
      @view_stack.get_page(@alerts_view).icon_name = 'bell-outline-symbolic'

      @view_switcher.stack = @view_stack

      content_box.append(@view_stack)

      @split_view.content = content_box
      @toast_overlay.child = @split_view

      main_box.append(@toast_overlay)

      self.content = main_box
    end

    def create_title_widget
      box = Gtk::Box.new(:vertical, 0)
      box.valign = :center

      title = Gtk::Label.new('Merkato')
      title.add_css_class('title')
      box.append(title)

      @last_updated_label = Gtk::Label.new('—')
      @last_updated_label.add_css_class('subtitle')
      box.append(@last_updated_label)

      box
    end

    def create_sort_menu
      menu = Gio::Menu.new
      menu.append('Alphabetical', 'win.sort::alphabetical')
      menu.append('Top Gains', 'win.sort::gains')
      menu.append('Top Losses', 'win.sort::losses')
      menu
    end

    def populate_category_sidebar
      Models::CategoryModel::CATEGORIES.each do |category_key, info|
        row = Adw::ActionRow.new
        row.title = info[:label]
        row.activatable = true
        row.instance_variable_set(:@category_key, category_key)

        icon = Gtk::Image.new
        icon.icon_name = info[:icon] || 'folder-symbolic'
        icon.pixel_size = 16
        row.add_prefix(icon)

        count_label = Gtk::Label.new('0')
        count_label.add_css_class('dim-label')
        count_label.add_css_class('caption')
        row.add_suffix(count_label)
        row.instance_variable_set(:@count_label, count_label)

        @category_list.append(row)
      end

      # Select "All" by default
      first_row = @category_list.row_at_index(0)
      @category_list.select_row(first_row) if first_row
    end

    def connect_controller_signals
      @controller.on_search_started { on_search_started }
      @controller.on_search_completed { |results, errors| on_search_completed(results, errors) }
      @controller.on_search_error { |msg| on_search_error(msg) }

      @controller.on_refresh_started { on_refresh_started }
      @controller.on_refresh_completed { |results, errors| on_refresh_completed(results, errors) }
      @controller.on_refresh_error { |msg| on_refresh_error(msg) }

      @controller.on_watchlist_loaded { |data| on_watchlist_loaded(data) }
      @controller.on_stock_added { |stock| on_stock_added(stock) }
      @controller.on_alerts_triggered { |alerts| on_alerts_triggered(alerts) }

      @category_model.on_counts_update { update_category_counts }
    end

    def connect_ui_signals
      @search_stock.on_activate { |text| on_search_clicked(text) }
      @search_stock.on_changed { |text| on_search_changed(text) }

      @sidebar_toggle.signal_connect('toggled') do |btn|
        @split_view.show_sidebar = btn.active?
      end

      @trash_toggle.signal_connect('toggled') do |btn|
        on_trash_mode_toggled(btn.active?)
      end

      @category_list.signal_connect('row-activated') do |_list, row|
        on_category_selected(row)
      end

      @list_stock.on_stock_remove_requested { |stock| on_stock_remove_requested(stock) }
      @list_stock.on_empty_state_changed { |empty| on_empty_state_changed(empty) }
      @list_stock.on_add_alert_requested { |stock| on_add_alert_from_list(stock) }

      @heatmap_view.on_stock_selected do |stock|
        url = "https://finance.yahoo.com/quote/#{stock.symbol}/"
        Gio::AppInfo.launch_default_for_uri(url, nil)
      end

      @alerts_view.on_add_alert_clicked { on_add_alert_clicked }

      @view_stack.signal_connect('notify::visible-child-name') do
        on_view_changed
      end

      signal_connect('close-request') { on_close_request }
    end

    def create_actions
      # Refresh action
      refresh_action = Gio::SimpleAction.new('refresh', nil)
      refresh_action.signal_connect('activate') { on_refresh_action }
      add_action(refresh_action)
      @refresh_action = refresh_action

      # Sort action
      sort_action = Gio::SimpleAction.new_stateful(
        'sort',
        GLib::VariantType.new('s'),
        GLib::Variant.new('s', 'alphabetical')
      )
      sort_action.signal_connect('activate') do |action, param|
        on_sort_action(action, param)
      end
      add_action(sort_action)
      @sort_action = sort_action
    end

    def initialize_app
      load_watchlist
      load_alerts
      on_refresh_action
      @controller.start_auto_update
      @trash_toggle.visible = !@list_stock.empty?
    end

    # === Category Callbacks ===

    def on_category_selected(row)
      return unless row

      category_key = row.instance_variable_get(:@category_key)
      filter_stocks_by_category(category_key) if category_key
    end

    def filter_stocks_by_category(category_key)
      filtered_stocks = @category_model.stocks_by_category(category_key)

      @list_stock.clear_all
      filtered_stocks.each { |stock| @list_stock.append_stock(stock) }

      sorted_stocks = @list_stock.all_stocks
      @heatmap_view.stocks = sorted_stocks
    end

    def update_category_counts
      (0...Models::CategoryModel::CATEGORIES.size).each do |i|
        row = @category_list.row_at_index(i)
        next unless row

        category_key = row.instance_variable_get(:@category_key)
        count_label = row.instance_variable_get(:@count_label)

        if category_key && count_label
          count = @category_model.category_count(category_key)
          count_label.label = count.to_s
        end
      end
    end

    # === Controller Callbacks ===

    def on_search_started
      @spinner.start
      @search_stock.freeze(true)
    end

    def on_search_completed(results, errors)
      @spinner.stop
      @search_stock.freeze(false)
      @search_stock.clear_entry
      update_timestamp
      save_watchlist
    end

    def on_search_error(error_msg)
      puts "ERROR: Search Error: #{error_msg}"
      @spinner.stop
      @search_stock.freeze(false)
    end

    def on_refresh_started
      @refresh_action.enabled = false
      @sort_action.enabled = false
      @spinner.start
      @search_stock.freeze(true)
      @trash_toggle.sensitive = false
    end

    def on_refresh_completed(results, errors)
      results.each do |_symbol, stock|
        @category_model.update_stock(stock)
        @list_stock.update_stock(stock)
      end

      @heatmap_view.stocks = @list_stock.all_stocks

      @spinner.stop
      @search_stock.freeze(false)
      @trash_toggle.sensitive = true
      @refresh_action.enabled = true
      @sort_action.enabled = true
      update_timestamp
    end

    def on_refresh_error(error_msg)
      puts "Refresh Error: #{error_msg}"
      @spinner.stop
      @search_stock.freeze(false)
      @trash_toggle.sensitive = true
      @refresh_action.enabled = true
      @sort_action.enabled = true
    end

    def on_watchlist_loaded(stocks_data)
      @last_updated_label.label = 'cached' if stocks_data&.any?
    end

    def on_stock_added(stock)
      @category_model.add_stock(stock)

      selected_row = @category_list.selected_row
      return unless selected_row

      current_category = selected_row.instance_variable_get(:@category_key)
      return unless current_category

      filtered = @category_model.stocks_by_category(current_category)
      if filtered.include?(stock)
        @list_stock.append_stock(stock)
        @heatmap_view.stocks = @list_stock.all_stocks
      end
    end

    def on_alerts_triggered(triggered_alerts)
      return if triggered_alerts.empty?

      triggered_alerts.each do |alert|
        message = "#{alert.symbol} reached $#{format('%.2f', alert.target_price)}!"

        toast = Adw::Toast.new(message)
        toast.timeout = 5
        toast.priority = :high
        @toast_overlay.add_toast(toast)

        send_system_notification(alert)
      end
    end

    def send_system_notification(alert)
      title = 'Price Alert Triggered'
      body = if alert.alert_type == 'above'
               "#{alert.symbol} reached $#{format('%.2f', alert.target_price)} (above target)"
             else
               "#{alert.symbol} reached $#{format('%.2f', alert.target_price)} (below target)"
             end

      notification = Gio::Notification.new(title)
      notification.body = body
      notification.priority = :high
      notification.set_default_action('app.show-alerts')

      application.send_notification("alert-#{alert.alert_id}", notification)
    end

    # === UI Callbacks ===

    def on_search_clicked(text)
      @controller.search_stocks(text) if text && !text.strip.empty?
    end

    def on_search_changed(text)
      if text && !text.empty?
        @controller.pause_auto_update
      else
        @controller.restart_auto_update
      end
    end

    def on_refresh_action
      @controller.refresh_stocks
    end

    def on_sort_action(action, param)
      sort_type = param.string
      action.state = param

      case sort_type
      when 'alphabetical'
        @list_stock.sort_alphabetical
      when 'gains'
        @list_stock.sort_by_gains
      when 'losses'
        @list_stock.sort_by_losses
      end

      @controller.save_sort_order(sort_type)
      @heatmap_view.stocks = @list_stock.all_stocks
    end

    def on_trash_mode_toggled(is_active)
      @list_stock.remove_enabled = is_active
      @search_stock.visible = !is_active
      @refresh_action.enabled = !is_active
      @sort_action.enabled = !is_active

      if is_active
        @controller.pause_auto_update
      else
        @controller.restart_auto_update
      end
    end

    def on_stock_remove_requested(stock)
      success = @list_stock.remove_stock_by_symbol(stock.symbol)
      return unless success

      @controller.remove_stock(stock.symbol)
      @category_model.remove_stock(stock.symbol)
      @heatmap_view.stocks = @list_stock.all_stocks
      save_watchlist
    end

    def on_empty_state_changed(is_empty)
      visible_child = @view_stack.visible_child_name
      is_list_view = visible_child == 'list'
      @trash_toggle.visible = is_list_view && !is_empty

      @trash_toggle.active = false if is_empty && @trash_toggle.active?
    end

    def on_view_changed
      visible_child = @view_stack.visible_child_name
      is_list_view = visible_child == 'list'
      @trash_toggle.visible = is_list_view && !@list_stock.empty?

      @trash_toggle.active = false if !is_list_view && @trash_toggle.active?
    end

    def on_close_request
      save_watchlist
      @controller.stop_auto_update
      false # Allow close
    end

    # === Alert Callbacks ===

    def on_add_alert_clicked
      dialog = Views::AlertDialog.new
      dialog.on_alert_created { |alert| on_alert_created(alert) }
      dialog.present(self)
    end

    def on_add_alert_from_list(stock)
      dialog = Views::AlertDialog.new(stock: stock)
      dialog.on_alert_created { |alert| on_alert_created(alert) }
      dialog.present(self)
    end

    def on_alert_created(alert)
      @controller.alert_manager.add_alert(alert)

      toast = Adw::Toast.new("Alert created for #{alert.symbol}")
      toast.timeout = 3
      @toast_overlay.add_toast(toast)
    end

    # === Helper Methods ===

    def update_timestamp
      @last_updated_label.label = Time.now.strftime('%H:%M:%S')
    end

    def load_watchlist
      stocks_data, sort_order = @controller.load_watchlist

      stocks_data&.each do |stock_data|
        stock = Models::Stock.from_h(stock_data)
        @category_model.add_stock(stock)
        @list_stock.append_stock(stock)
      end

      if sort_order
        @sort_action.state = GLib::Variant.new('s', sort_order)
        case sort_order
        when 'alphabetical'
          @list_stock.sort_alphabetical
        when 'gains'
          @list_stock.sort_by_gains
        when 'losses'
          @list_stock.sort_by_losses
        end
      end

      update_category_counts
      @heatmap_view.stocks = @list_stock.all_stocks
    end

    def save_watchlist
      all_stocks = @category_model.stocks_by_category('All')
      @controller.save_watchlist(all_stocks)
    end

    def load_alerts
      @controller.alert_manager.load
    end
  end
end
