# alert_manager.rb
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

require 'json'
require 'fileutils'
require 'time'

module Merkato
  module Managers
    # Price alert manager.
    # Responsible for CRUD, persistence and alert verification.
    class AlertManager
      attr_reader :alerts_file

      def initialize(app_name: 'merkato')
        config_dir = File.join(config_home, app_name)
        FileUtils.mkdir_p(config_dir)

        @alerts_file = File.join(config_dir, 'alerts.json')
        puts "Alerts file: #{@alerts_file}"

        @alerts = []
        @on_alert_triggered = []
        @on_alerts_changed = []
      end

      # === CRUD Operations ===

      # Add a new alert.
      # @param alert [Alert] Alert object to add
      # @return [Boolean] True if successfully added
      def add_alert(alert)
        @alerts << alert
        save
        notify_alerts_changed
        puts "Alert added: #{alert}"
        true
      rescue StandardError => e
        warn "ERROR: Failed to add alert: #{e.message}"
        false
      end

      # Remove an alert by ID.
      # @param alert_id [String] ID of the alert to remove
      # @return [Boolean] True if successfully removed
      def remove_alert(alert_id)
        @alerts.reject! { |a| a.alert_id == alert_id }
        save
        notify_alerts_changed
        puts "Alert removed: #{alert_id}"
        true
      rescue StandardError => e
        warn "ERROR: Failed to remove alert: #{e.message}"
        false
      end

      # Update an existing alert.
      # @param alert [Alert] Updated Alert object
      # @return [Boolean] True if successfully updated
      def update_alert(alert)
        index = @alerts.find_index { |a| a.alert_id == alert.alert_id }
        return false unless index

        @alerts[index] = alert
        save
        notify_alerts_changed
        puts "Alert updated: #{alert}"
        true
      rescue StandardError => e
        warn "ERROR: Failed to update alert: #{e.message}"
        false
      end

      # Find an alert by ID.
      # @param alert_id [String] Alert ID
      # @return [Alert, nil] Alert object or nil if not found
      def get_alert(alert_id)
        @alerts.find { |a| a.alert_id == alert_id }
      end

      # Return all alerts.
      # @return [Array<Alert>] Copy of alerts array
      def all_alerts
        @alerts.dup
      end

      # Return alerts for a specific symbol.
      # @param symbol [String] Ticker symbol
      # @return [Array<Alert>] List of Alert objects
      def alerts_for_symbol(symbol)
        @alerts.select { |a| a.symbol == symbol }
      end

      # Return only active alerts.
      # @return [Array<Alert>] List of active Alert objects
      def active_alerts
        @alerts.select { |a| a.enabled && !a.triggered? }
      end

      # Return only triggered alerts.
      # @return [Array<Alert>] List of triggered Alert objects
      def triggered_alerts
        @alerts.select(&:triggered?)
      end

      # === Alert Verification ===

      # Check alerts for a symbol.
      # @param symbol [String] Ticker symbol
      # @param current_price [Float] Current price
      # @return [Array<Alert>] List of triggered alerts
      def check_alerts(symbol, current_price)
        triggered = []

        @alerts.each do |alert|
          next unless alert.symbol == symbol

          alert.last_price = current_price

          if alert.check_condition(current_price)
            alert.trigger!
            triggered << alert
            puts "ALERT TRIGGERED: #{alert}"
            notify_alert_triggered(alert)
          end
        end

        if triggered.any?
          save
          notify_alerts_changed
        end

        triggered
      end

      # Check alerts for multiple symbols.
      # @param prices [Hash] Hash of {symbol => price}
      # @return [Array<Alert>] All triggered alerts
      def check_all_alerts(prices)
        all_triggered = []
        prices.each do |symbol, price|
          triggered = check_alerts(symbol, price)
          all_triggered.concat(triggered)
        end
        all_triggered
      end

      # === Persistence ===

      # Load alerts from file.
      # @return [Boolean] True if successfully loaded
      def load
        return true unless File.exist?(@alerts_file)

        begin
          data = JSON.parse(File.read(@alerts_file))
          alerts_data = data['alerts'] || []
          @alerts = alerts_data.map { |a| Models::Alert.from_h(a) }

          puts "Loaded #{@alerts.size} alerts"
          notify_alerts_changed
          true
        rescue JSON::ParserError => e
          warn "ERROR: Invalid JSON in alerts file: #{e.message}"
          false
        rescue StandardError => e
          warn "ERROR: Failed to load alerts: #{e.message}"
          false
        end
      end

      # Save alerts to file.
      # @return [Boolean] True if successfully saved
      def save
        alerts_data = @alerts.map(&:to_h)

        data = {
          'alerts' => alerts_data,
          'last_updated' => Time.now.iso8601,
          'version' => '0.2.1'
        }

        File.write(@alerts_file, JSON.pretty_generate(data))
        puts "Saved #{@alerts.size} alerts"
        true
      rescue StandardError => e
        warn "ERROR: Failed to save alerts: #{e.message}"
        false
      end

      # Remove all alerts.
      # @return [Boolean] True if successfully removed
      def clear
        @alerts = []
        result = save
        notify_alerts_changed
        result
      end

      # === Statistics ===

      def count
        @alerts.size
      end

      def active_count
        active_alerts.size
      end

      def triggered_count
        triggered_alerts.size
      end

      def stats
        {
          total: count,
          active: active_count,
          triggered: triggered_count,
          disabled: @alerts.count { |a| !a.enabled }
        }
      end

      # === Event Subscriptions ===

      def on_alert_triggered(&block)
        @on_alert_triggered << block
      end

      def on_alerts_changed(&block)
        @on_alerts_changed << block
      end

      private

      def config_home
        ENV['XDG_CONFIG_HOME'] || File.join(Dir.home, '.config')
      end

      def notify_alert_triggered(alert)
        @on_alert_triggered.each { |callback| callback.call(alert) }
      end

      def notify_alerts_changed
        @on_alerts_changed.each { |callback| callback.call }
      end
    end
  end
end
