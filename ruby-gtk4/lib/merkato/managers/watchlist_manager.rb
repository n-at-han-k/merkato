# watchlist_manager.rb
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
    # Manager for watchlist persistence.
    class WatchlistManager
      attr_reader :watchlist_file

      def initialize(app_name: 'merkato')
        config_dir = File.join(config_home, app_name)
        FileUtils.mkdir_p(config_dir)

        @watchlist_file = File.join(config_dir, 'watchlist.json')
        puts "Watchlist file: #{@watchlist_file}"
      end

      # Load watchlist from file.
      # @return [Array<Hash>] Array of stock data hashes
      def load
        return [] unless File.exist?(@watchlist_file)

        begin
          data = JSON.parse(File.read(@watchlist_file))
          stocks_data = data['stocks'] || []
          last_updated = data['last_updated'] || 'unknown'

          puts "Loaded #{stocks_data.size} tickers from watchlist (last updated: #{last_updated})"
          stocks_data
        rescue JSON::ParserError => e
          warn "ERROR: Invalid JSON in watchlist file: #{e.message}"
          []
        rescue StandardError => e
          warn "ERROR: Failed to load watchlist: #{e.message}"
          []
        end
      end

      # Save watchlist to file.
      # @param stocks [Array] List of Stock objects or hashes
      # @return [Boolean] True if saved successfully
      def save(stocks)
        unless stocks.is_a?(Array)
          warn 'ERROR: stocks must be an array'
          return false
        end

        begin
          stocks_data = stocks.map do |stock|
            if stock.respond_to?(:to_h)
              stock.to_h
            elsif stock.is_a?(Hash)
              stock
            else
              warn "WARNING: Unknown stock type: #{stock.class}"
              nil
            end
          end.compact

          data = {
            'stocks' => stocks_data,
            'last_updated' => Time.now.iso8601,
            'version' => '0.2.0'
          }

          File.write(@watchlist_file, JSON.pretty_generate(data))
          puts "Saved #{stocks_data.size} tickers to watchlist"
          true
        rescue StandardError => e
          warn "ERROR: Failed to save watchlist: #{e.message}"
          false
        end
      end

      # Save sort order to file.
      # @param sort_order [String] Sort type
      # @return [Boolean] True if saved successfully
      def save_sort_order(sort_order)
        sort_file = File.join(File.dirname(@watchlist_file), 'sort_order.txt')
        File.write(sort_file, sort_order)
        true
      rescue StandardError => e
        warn "Error saving sort order: #{e.message}"
        false
      end

      # Load sort order from file.
      # @return [String] Sort order (default: 'alphabetical')
      def load_sort_order
        sort_file = File.join(File.dirname(@watchlist_file), 'sort_order.txt')
        return 'alphabetical' unless File.exist?(sort_file)

        File.read(sort_file).strip
      rescue StandardError => e
        warn "Error loading sort order: #{e.message}"
        'alphabetical'
      end

      # Clear watchlist.
      def clear
        save([])
      end

      # Check if watchlist file exists.
      def exists?
        File.exist?(@watchlist_file)
      end

      # Get count of stocks in watchlist.
      def count
        load.size
      end

      private

      def config_home
        ENV['XDG_CONFIG_HOME'] || File.join(Dir.home, '.config')
      end
    end
  end
end
