# alert.rb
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

require 'securerandom'
require 'time'

module Merkato
  module Models
    # Data model to represent a price alert.
    class Alert
      attr_accessor :alert_id, :symbol, :alert_type, :target_price,
                    :enabled, :created_at, :triggered_at, :last_price

      # Initialize an Alert.
      #
      # @param alert_id [String] Unique alert ID
      # @param symbol [String] Ticker symbol (e.g. 'AAPL')
      # @param alert_type [String] Alert type ('above' for maximum, 'below' for minimum)
      # @param target_price [Float] Target price
      # @param enabled [Boolean] Whether the alert is active
      # @param created_at [String] Creation date (ISO format)
      # @param triggered_at [String] Date when triggered (ISO format or nil)
      # @param last_price [Float] Last checked price
      def initialize(
        alert_id: nil,
        symbol: '',
        alert_type: 'above',
        target_price: 0.0,
        enabled: true,
        created_at: nil,
        triggered_at: nil,
        last_price: 0.0
      )
        @alert_id = alert_id || SecureRandom.uuid
        @symbol = symbol
        @alert_type = alert_type
        @target_price = target_price.to_f
        @enabled = enabled
        @created_at = created_at || Time.now.iso8601
        @triggered_at = triggered_at
        @last_price = last_price.to_f
      end

      # Check if the alert has been triggered.
      # @return [Boolean] True if triggered_at is not nil
      def triggered?
        !@triggered_at.nil? && @triggered_at != ''
      end

      # Check if the alert condition has been met.
      # @param current_price [Float] Current stock price
      # @return [Boolean] True if the condition has been met
      def check_condition(current_price)
        return false unless @enabled
        return false if triggered?

        case @alert_type
        when 'above'
          current_price >= @target_price
        when 'below'
          current_price <= @target_price
        else
          false
        end
      end

      # Mark the alert as triggered.
      def trigger!
        @triggered_at = Time.now.iso8601
      end

      # Reset the alert (clear triggered_at).
      def reset!
        @triggered_at = nil
      end

      # Return readable type for display.
      # @return [String] 'Above' or 'Below'
      def display_type
        @alert_type == 'above' ? 'Above' : 'Below'
      end

      # Return alert status for display.
      # @return [String] 'Active', 'Triggered', or 'Disabled'
      def status_display
        if !@enabled
          'Disabled'
        elsif triggered?
          'Triggered'
        else
          'Active'
        end
      end

      # Convert the Alert to a hash.
      # @return [Hash] Hash with all alert data
      def to_h
        {
          alert_id: @alert_id,
          symbol: @symbol,
          alert_type: @alert_type,
          target_price: @target_price,
          enabled: @enabled,
          created_at: @created_at,
          triggered_at: @triggered_at,
          last_price: @last_price
        }
      end

      # Create an Alert from a hash.
      # @param data [Hash] Hash with alert data
      # @return [Alert] Alert instance
      def self.from_h(data)
        new(
          alert_id: data[:alert_id] || data['alert_id'],
          symbol: data[:symbol] || data['symbol'] || '',
          alert_type: data[:alert_type] || data['alert_type'] || 'above',
          target_price: data[:target_price] || data['target_price'] || 0.0,
          enabled: data.key?(:enabled) ? data[:enabled] : (data.key?('enabled') ? data['enabled'] : true),
          created_at: data[:created_at] || data['created_at'],
          triggered_at: data[:triggered_at] || data['triggered_at'],
          last_price: data[:last_price] || data['last_price'] || 0.0
        )
      end

      # String representation of the Alert.
      def to_s
        "#{@symbol}: #{display_type} #{@target_price}"
      end

      # Technical representation of the Alert.
      def inspect
        "Alert(symbol='#{@symbol}', type='#{@alert_type}', " \
        "target=#{@target_price}, status='#{status_display}')"
      end
    end
  end
end
