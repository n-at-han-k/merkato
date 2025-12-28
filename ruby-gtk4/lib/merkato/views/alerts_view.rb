# alerts_view.rb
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
  module Views
    # View for managing price alerts.
    class AlertsView < Gtk::Box
      type_register

      attr_accessor :alert_manager

      def initialize(alert_manager: nil)
        super(orientation: :vertical)

        @alert_manager = alert_manager
        @on_add_alert_clicked = []

        setup_ui

        if @alert_manager
          @alert_manager.on_alerts_changed { refresh }
          refresh
        end
      end

      def alert_manager=(manager)
        @alert_manager = manager
        @alert_manager.on_alerts_changed { refresh }
        refresh
      end

      def refresh
        return unless @alert_manager

        # Clear lists
        clear_list(@active_list)
        clear_list(@triggered_list)
        clear_list(@disabled_list)

        # Get alerts
        active = []
        triggered = []
        disabled = []

        @alert_manager.all_alerts.each do |alert|
          if !alert.enabled
            disabled << alert
          elsif alert.triggered?
            triggered << alert
          else
            active << alert
          end
        end

        # Show/hide empty state
        total = active.size + triggered.size + disabled.size
        has_alerts = total > 0
        @empty_state.visible = !has_alerts
        @alerts_container.visible = has_alerts

        return unless has_alerts

        # Populate lists
        if active.any?
          @active_group.visible = true
          active.each { |alert| @active_list.append(create_alert_row(alert)) }
        else
          @active_group.visible = false
        end

        if triggered.any?
          @triggered_group.visible = true
          triggered.each { |alert| @triggered_list.append(create_alert_row(alert)) }
        else
          @triggered_group.visible = false
        end

        if disabled.any?
          @disabled_group.visible = true
          disabled.each { |alert| @disabled_list.append(create_alert_row(alert)) }
        else
          @disabled_group.visible = false
        end
      end

      def on_add_alert_clicked(&block)
        @on_add_alert_clicked << block
      end

      private

      def setup_ui
        # Header bar
        header = Adw::HeaderBar.new
        header.title_widget = Adw::WindowTitle.new('Alerts', '')

        add_btn = Gtk::Button.new
        add_btn.icon_name = 'list-add-symbolic'
        add_btn.tooltip_text = 'Add Alert'
        add_btn.signal_connect('clicked') { @on_add_alert_clicked.each(&:call) }
        header.pack_start(add_btn)

        append(header)

        # Main content
        @empty_state = Adw::StatusPage.new
        @empty_state.icon_name = 'bell-outline-symbolic'
        @empty_state.title = 'No Alerts'
        @empty_state.description = 'Add price alerts to get notified when stocks reach your target price'
        @empty_state.vexpand = true

        @alerts_container = Gtk::ScrolledWindow.new
        @alerts_container.vexpand = true

        container_box = Gtk::Box.new(:vertical, 12)
        container_box.margin_start = 12
        container_box.margin_end = 12
        container_box.margin_top = 12
        container_box.margin_bottom = 12

        # Active alerts group
        @active_group = Adw::PreferencesGroup.new
        @active_group.title = 'Active Alerts'
        @active_list = Gtk::ListBox.new
        @active_list.selection_mode = :none
        @active_list.add_css_class('boxed-list')
        @active_group.add(@active_list)
        container_box.append(@active_group)

        # Triggered alerts group
        @triggered_group = Adw::PreferencesGroup.new
        @triggered_group.title = 'Triggered Alerts'
        @triggered_list = Gtk::ListBox.new
        @triggered_list.selection_mode = :none
        @triggered_list.add_css_class('boxed-list')
        @triggered_group.add(@triggered_list)
        container_box.append(@triggered_group)

        # Disabled alerts group
        @disabled_group = Adw::PreferencesGroup.new
        @disabled_group.title = 'Disabled Alerts'
        @disabled_list = Gtk::ListBox.new
        @disabled_list.selection_mode = :none
        @disabled_list.add_css_class('boxed-list')
        @disabled_group.add(@disabled_list)
        container_box.append(@disabled_group)

        @alerts_container.child = container_box

        append(@empty_state)
        append(@alerts_container)
      end

      def clear_list(listbox)
        while (row = listbox.row_at_index(0))
          listbox.remove(row)
        end
      end

      def create_alert_row(alert)
        row = Adw::ActionRow.new
        row.instance_variable_set(:@alert, alert)

        # Title
        title = "#{alert.symbol} - #{alert.display_type} $#{format('%.2f', alert.target_price)}"
        row.title = title

        # Subtitle
        subtitle_parts = ["Status: #{alert.status_display}"]
        subtitle_parts << "Last: $#{format('%.2f', alert.last_price)}" if alert.last_price > 0

        if alert.triggered? && alert.triggered_at
          begin
            dt = Time.parse(alert.triggered_at)
            subtitle_parts << "Triggered: #{dt.strftime('%Y-%m-%d %H:%M')}"
          rescue StandardError
            # Ignore parse errors
          end
        end

        row.subtitle = subtitle_parts.join(' • ')

        # Prefix icon
        icon_name = alert.alert_type == 'above' ? 'go-up-symbolic' : 'go-down-symbolic'
        icon = Gtk::Image.new
        icon.icon_name = icon_name
        icon.pixel_size = 16
        row.add_prefix(icon)

        # Action buttons
        actions_box = Gtk::Box.new(:horizontal, 6)

        # Toggle button
        if alert.enabled
          toggle_btn = Gtk::Button.new
          toggle_btn.icon_name = 'media-playback-pause-symbolic'
          toggle_btn.tooltip_text = 'Disable alert'
        else
          toggle_btn = Gtk::Button.new
          toggle_btn.icon_name = 'media-playback-start-symbolic'
          toggle_btn.tooltip_text = 'Enable alert'
        end
        toggle_btn.add_css_class('flat')
        toggle_btn.signal_connect('clicked') { on_toggle_alert(alert) }
        actions_box.append(toggle_btn)

        # Reset button (if triggered)
        if alert.triggered?
          reset_btn = Gtk::Button.new
          reset_btn.icon_name = 'view-refresh-symbolic'
          reset_btn.tooltip_text = 'Reset alert'
          reset_btn.add_css_class('flat')
          reset_btn.signal_connect('clicked') { on_reset_alert(alert) }
          actions_box.append(reset_btn)
        end

        # Delete button
        delete_btn = Gtk::Button.new
        delete_btn.icon_name = 'user-trash-symbolic'
        delete_btn.tooltip_text = 'Delete alert'
        delete_btn.add_css_class('flat')
        delete_btn.add_css_class('circular')
        delete_btn.add_css_class('destructive-action')
        delete_btn.signal_connect('clicked') { on_delete_alert(alert) }
        actions_box.append(delete_btn)

        row.add_suffix(actions_box)
        row.activatable = false

        row
      end

      def on_toggle_alert(alert)
        alert.enabled = !alert.enabled
        @alert_manager.update_alert(alert)
      end

      def on_reset_alert(alert)
        alert.reset!
        @alert_manager.update_alert(alert)
      end

      def on_delete_alert(alert)
        @alert_manager.remove_alert(alert.alert_id)
      end
    end
  end
end
